shader_type spatial;
// The towns' buildings and the dungeons (CosmosTown, CosmosDungeon): one mesh
// a town, each piece's part of the palette in its vertices (COLOR.r = the
// slot: walls, stone, columns, frescos, trim...; COLOR.g = a little variation
// a piece; COLOR.b = its base's height, mod 8 m) - the colours themselves are
// these parameters: a town recoloured by setting them. Its surfaces made here,
// procedurally, on the face's own plane: plaster mottled by the world's noise, cut stone
// in courses of ashlar blocks (their joints darker, each block its own tone),
// the frescoes' running spirals between red borders, wood's grain; grime near
// the ground. The joints and the blocks' faces in relief (the normal bent by
// the pattern's height: no triangles). Slots past the palette (CosmosTown's
// rich towns - Minoa's): 15 a picture painted on one quad (COLOR.g, COLOR.b across
// and up it, COLOR.a which: frescoes of dolphins, the bull leapers, lilies,
// figure-of-eight shields; a labrys banner, a floor's medallion, an awning's
// stripes), 16 gilt, 17 glowing blue glass, 18 leaves, 19 blossoms, 20 a frieze
// of round beam ends, 21 a painted wall (by the height over its storey's foot:
// a dado of running waves, the field in the house's colour, white under the cornice).
// The towns' places (TownPlaces - squares, parks, canals): 22 still water in a basin (a fountain's, a pond's -
// COLOR.g over a half: ice), 23 packed earth and gravel (COLOR.g: dark soil .. pale sand), 24 a lawn (COLOR.g
// over a half: a cold world's frosted gravel); pictures 8 an awning's cloth in the empire's colours, 9 a pebble
// floor's roundel in them. 25 a lit window (TownLamps: lamplight behind it, by night - COLOR.g how bright).
render_mode cull_back;
#ifndef GAME_TIME_DECL
#define GAME_TIME_DECL
global uniform float game_time;   // (the world's clock: stops while the game is paused - TIME never does; scripts/core/game_clock.gd)
#endif
#include "res://shaders/world/lod_morph.gdshaderinc"
#include "res://shaders/world/relief.gdshaderinc"

global uniform float amb_flame_t;      // (the ambient motion clips - ambient_clips.gd: the flames' clock shift, flicker and sway multipliers; 0 / 1 / 1 = as ever)
global uniform float amb_flame_flick;
global uniform float amb_flame_sway;
uniform vec4 slot_color[14];
uniform vec4 slot_look[14];   // x roughness, y metallic (13: a town lamp's metal - TownLamps)
uniform float ashlar = 1.0;
uniform float cyclopean = 0.0;   // (Mycenae's: the cut stone in great many-sided blocks)
uniform int band_style = 0;      // the fresco band: 0 running spirals, 1 the meander, 2 lambdas, 3 rosettes, 4 egg and dart
uniform vec3 band_ink : source_color = vec3(0.93, 0.88, 0.74);
uniform vec4 paint_color[9];     // (built pieces - BuildKit: COLOR.a = 1 - paint / 16, a paint over the plaster, wood, tiles)
uniform vec3 glow_color : source_color = vec3(1.0, 0.55, 0.18);   // (slot 12: a lamp's flame, a kiln's mouth)
uniform float rich = 0.0;         // (Minoa's towns: paving in flagstones, roofs in slabs, the jars' painted bands)
uniform vec3 gilt_color : source_color = vec3(0.98, 0.7, 0.26);     // (slot 16)
uniform vec3 glass_color : source_color = vec3(0.1, 0.48, 0.95);    // (slot 17: lit from within, brighter by night)
uniform vec3 leaf_color : source_color = vec3(0.2, 0.36, 0.13);     // (slot 18)
instance uniform float lamp_lit = 1.0;   // (slot 14: a town lamp's flame - TownLamps: 0 by day (sunk into its bowl, out), 1 by night)
uniform sampler3D noise_tex : filter_linear, repeat_enable;   // (the world's 3D noise: the plaster's mottling, three lookups)   // 1: the stone slot in courses; 2: the walls too (a dungeon); 0: rough (a cave)

varying vec3 v_obj;
varying vec3 v_n;

float hash(vec3 p) {
	return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

void vertex() {
	if (int(COLOR.r * 255.0 + 0.5) == 14) {
		// (a town lamp's flame: COLOR.g how far up it, COLOR.b its height - swaying, flickering
		// taller and shorter; by day sunk to its foot: its bowl's oil)
		float up = COLOR.g;
		float h = COLOR.b;
		float ph = VERTEX.x * 1.7 + VERTEX.z * 2.3;
		float sway = up * up * h * 0.16 * lamp_lit * amb_flame_sway;
		float gt = game_time + amb_flame_t;
		VERTEX.x += sin(gt * 5.3 + ph + up * 2.0) * sway;
		VERTEX.z += cos(gt * 4.1 + ph * 1.3 + up * 1.6) * sway;
		VERTEX.y += up * h * (0.1 * amb_flame_flick * sin(gt * 9.0 + ph * 2.0) * lamp_lit - (1.0 - lamp_lit));
		NORMAL = normalize(mix(vec3(0.0, 1.0, 0.0), NORMAL, lamp_lit));
	}
	v_obj = VERTEX;
	v_n = NORMAL;
	lod_morph(VERTEX, NORMAL, CUSTOM2, CUSTOM3, lod_select(MODEL_MATRIX, MAIN_CAM_INV_VIEW_MATRIX));   // (its level of detail sliding into the next: LodMorph)
	if (int(COLOR.r * 255.0 + 0.5) == 25 && lamp_lit < 0.02) {
		VERTEX = vec3(0.0);   // (a lit window's lamplight by day: folded to a point, not drawn - the room seen through it)
	}
}

vec2 hash22(vec2 p) {
	return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453);
}

// Many-sided blocks: x how far from a joint (0 on it), y the block's own number.
vec2 polygons(vec2 uv) {
	vec2 g = floor(uv);
	vec2 f = fract(uv);
	float d1 = 9.0, d2 = 9.0, id = 0.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 o = vec2(float(i), float(j));
			vec2 h = hash22(g + o);
			float d = length(o + 0.15 + 0.7 * h - f);
			if (d < d1) { d2 = d1; d1 = d; id = h.x; } else if (d < d2) { d2 = d; }
		}
	}
	return vec2(d2 - d1, id);
}

float bseg(vec2 p, vec2 a, vec2 b, float w) {
	vec2 pa = p - a, ba = b - a;
	float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
	return 1.0 - smoothstep(w, w * 1.2, length(pa - ba * h));
}

// The band's pattern (x: along, in repeats; y: 0 at its foot .. 1): 1 where its ink is.
float band_at(float x, float y) {
	float ink = 0.0;
	if (band_style == 1) {
		ink += step(0.08, x) * step(x, 0.2) * step(0.22, y) * step(y, 0.78);
		ink += step(0.08, x) * step(x, 0.8) * step(0.66, y) * step(y, 0.78);
		ink += step(0.68, x) * step(x, 0.8) * step(0.36, y) * step(y, 0.78);
		ink += step(0.38, x) * step(x, 0.8) * step(0.36, y) * step(y, 0.48);
		ink += step(0.38, x) * step(x, 0.5) * step(0.22, y) * step(y, 0.48);
		ink += step(0.22, y) * step(y, 0.34) * (step(0.38, x) + step(x, 0.2));
	} else if (band_style == 2) {
		ink = bseg(vec2(abs(x - 0.5), y), vec2(0.0, 0.76), vec2(0.26, 0.26), 0.06);
	} else if (band_style == 3) {
		vec2 q = vec2(x - 0.5, y - 0.5) * 2.0;
		float r = length(q);
		float a = atan(q.y, q.x);
		ink = step(r, 0.3 + 0.32 * pow(abs(cos(a * 4.0)), 0.7)) * step(0.18, r);
		ink = max(ink, step(r, 0.12));
	} else if (band_style == 4) {
		// (eggs between darts)
		vec2 e = vec2((x - 0.35) / 0.24, (y - 0.5) / 0.34);
		ink = step(dot(e, e), 1.0) * (1.0 - step(dot(e * 1.5, e * 1.5), 1.0));
		ink = max(ink, bseg(vec2(x, y), vec2(0.82, 0.8), vec2(0.82, 0.3), 0.035));
		ink = max(ink, bseg(vec2(abs(x - 0.82), y), vec2(0.0, 0.2), vec2(0.07, 0.34), 0.03));
	}
	return clamp(ink, 0.0, 1.0);
}

// The face's own 2D coordinates (m): across it and up it (or x, z on top).
vec2 face_uv(vec3 p, vec3 n) {
	if (abs(n.y) > 0.7) return p.xz;
	return abs(n.x) > abs(n.z) ? vec2(p.z, p.y) : vec2(p.x, p.y);
}

// --- Painted things (the rich towns'): shapes by their distance, inked ---------------------------

vec3 srgb(float r, float g, float b) {
	return pow(vec3(r, g, b), vec3(2.2));
}

float inked(float d, float aa) {
	return 1.0 - smoothstep(-aa, aa, d);
}

float sd_seg(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a, ba = b - a;
	return length(pa - ba * clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0));
}

float sd_ell(vec2 p, vec2 c, vec2 r) {   // (near enough to an ellipse's distance: a circle's, scaled)
	return (length((p - c) / r) - 1.0) * min(r.x, r.y);
}

float sd_tri(vec2 p, vec2 a, vec2 b, vec2 c) {
	vec2 e0 = b - a, e1 = c - b, e2 = a - c;
	vec2 v0 = p - a, v1 = p - b, v2 = p - c;
	vec2 q0 = v0 - e0 * clamp(dot(v0, e0) / dot(e0, e0), 0.0, 1.0);
	vec2 q1 = v1 - e1 * clamp(dot(v1, e1) / dot(e1, e1), 0.0, 1.0);
	vec2 q2 = v2 - e2 * clamp(dot(v2, e2) / dot(e2, e2), 0.0, 1.0);
	float s = sign(e0.x * e2.y - e0.y * e2.x);
	vec2 d = min(min(vec2(dot(q0, q0), s * (v0.x * e0.y - v0.y * e0.x)), vec2(dot(q1, q1), s * (v1.x * e1.y - v1.y * e1.x))),
		vec2(dot(q2, q2), s * (v2.x * e2.y - v2.y * e2.x)));
	return -sqrt(d.x) * sign(d.y);
}

// One running spiral in its cell (p: -1..1 across it).
float spiral(vec2 p) {
	float r = length(p);
	float a = atan(p.y, p.x) / 6.2831853;
	float sp = fract(a + r * 1.6);
	return (1.0 - smoothstep(0.1, 0.17, abs(sp - 0.5))) * (1.0 - smoothstep(0.78, 0.86, r));
}

// The running wave (x: along, in repeats; y: 0 at its foot .. 1): the sea, each wave rising and curling over.
float wave(float x, float y, float aa) {
	vec2 p = vec2(fract(x), y);
	vec2 q = p - vec2(0.5, 0.6);
	float r = length(q);
	float sea = p.y - 0.34;
	float curl = abs(r - 0.22) - 0.07;
	if (q.x < 0.0 && q.y < 0.0 && q.y < 0.36 * q.x) {
		curl = length(q - vec2(-0.207, -0.075)) - 0.07;   // (open under its tip: the curl's round end)
	}
	// (the wave's back: rising out of the sea to the curl's side)
	float rise = max(max(p.y - 0.34 - 0.27 * smoothstep(1.0, 0.72, p.x), 0.5 - p.x), 0.22 - r);
	return max(max(inked(sea, aa), inked(curl, aa)), inked(rise, aa));
}

// A dolphin (about 1 long, its nose to +x, its back's middle a little over the origin): x its body, y its pale
// belly, z its stripe and eye.
vec3 dolphin(vec2 q, float aa) {
	float la = length(q - vec2(0.0, -0.32));
	float lc = length(q - vec2(0.0, -0.62));
	float body = max(la - 0.5, 0.62 - lc);
	body = min(body, sd_tri(q, vec2(-0.02, 0.165), vec2(0.13, 0.15), vec2(-0.1, 0.31)));     // (its back fin)
	body = min(body, sd_tri(q, vec2(-0.44, -0.2), vec2(-0.67, -0.12), vec2(-0.6, -0.43)));   // (its tail)
	body = min(body, sd_seg(q, vec2(0.45, -0.215), vec2(0.57, -0.275)) - 0.022);             // (its beak)
	body = min(body, sd_tri(q, vec2(0.14, -0.01), vec2(0.27, -0.055), vec2(0.1, -0.2)));     // (a flipper)
	float b = inked(body, aa);
	float belly = inked(lc - 0.69, aa) * b;
	float mark = max(inked(abs(la - 0.415) - 0.012, aa) * inked(body + 0.03, aa), inked(length(q - vec2(0.37, -0.03)) - 0.02, aa));
	return vec3(b, belly, mark);
}

void put_dolphin(inout vec3 col, vec2 p, vec2 at, float s, float ang, float flip, float aa) {
	vec2 q = p - at;
	q = vec2(q.x * cos(ang) + q.y * sin(ang), -q.x * sin(ang) + q.y * cos(ang)) / s;
	q.x *= flip;
	vec3 d = dolphin(q, aa / s);
	col = mix(col, srgb(0.13, 0.27, 0.55), d.x);
	col = mix(col, srgb(0.95, 0.93, 0.84), d.y);
	col = mix(col, srgb(0.86, 0.6, 0.2), d.z * (1.0 - d.y));
	col = mix(col, vec3(0.01), inked(length(q - vec2(0.37, -0.03)) - 0.012, aa / s));
}

// A lily's flower at the origin (up +y): 1 where its petals are, 2 its anthers.
float lily(vec2 q, float aa) {
	float pet = sd_ell(q, vec2(0.0, 0.045), vec2(0.016, 0.05));
	for (int k = -1; k <= 1; k += 2) {
		vec2 c = vec2(float(k) * 0.06, 0.0);
		pet = min(pet, max(abs(length(q - c) - 0.06) - 0.013, -q.y - 0.004));
	}
	float an = min(min(length(q - vec2(-0.032, 0.085)), length(q - vec2(0.032, 0.085))), length(q - vec2(0.0, 0.112))) - 0.012;
	return max(inked(pet, aa), 2.0 * inked(an, aa));
}

// A wall fresco's frame (p in its own metres-like units, `size` its far corner).
void framed(inout vec3 col, vec2 p, vec2 size, float aa) {
	float e = min(min(p.x, size.x - p.x), min(p.y, size.y - p.y));
	col = mix(col, srgb(0.93, 0.9, 0.8), inked(e - 0.075, aa));
	col = mix(col, srgb(0.5, 0.1, 0.07), inked(e - 0.055, aa));
	col = mix(col, srgb(0.1, 0.07, 0.06), inked(abs(e - 0.085) - 0.005, aa));
}

// Picture `id` at (u, v) of its quad: its colour, .a how much of it is gilt.
vec4 picture(int id, vec2 uv, float aa) {
	vec3 col = vec3(0.5);
	float gilt = 0.0;
	if (id == 1) {
		// Dolphins over the sea's floor (2 x 1).
		vec2 p = vec2(uv.x * 2.0, uv.y);
		aa *= 2.0;
		col = srgb(0.72, 0.86, 0.9);
		float rip = sin(p.x * 9.0 + sin(p.y * 7.0) * 1.5) * sin(p.y * 11.0 + p.x * 3.0);
		col = mix(col, srgb(0.52, 0.74, 0.88), smoothstep(0.2, 0.7, rip) * 0.6);
		float floor_y = 0.17 + 0.035 * sin(p.x * 8.0) + 0.02 * sin(p.x * 21.0 + 1.0);
		col = mix(col, srgb(0.82, 0.62, 0.3), inked(p.y - floor_y, aa));
		col = mix(col, srgb(0.55, 0.2, 0.12), inked(abs(p.y - floor_y) - 0.008, aa));
		col = mix(col, srgb(0.2, 0.42, 0.75), inked(length(vec2(fract(p.x * 4.0 + 0.3) - 0.5, (p.y - 0.12) * 4.0)) - 0.16, aa * 4.0) * step(p.y, floor_y));
		put_dolphin(col, p, vec2(0.56, 0.6), 0.62, 0.22, 1.0, aa);
		put_dolphin(col, p, vec2(1.42, 0.62), 0.6, -0.18, -1.0, aa);
		put_dolphin(col, p, vec2(1.0, 0.36), 0.4, 0.05, 1.0, aa);
		framed(col, p, vec2(2.0, 1.0), aa);
	} else if (id == 2) {
		// The bull leapers (2 x 1): the charging bull, one vaulting over its back, one behind it.
		vec2 p = vec2(uv.x * 2.0, uv.y);
		aa *= 2.0;
		col = srgb(0.36, 0.6, 0.82);
		col = mix(col, srgb(0.86, 0.7, 0.36), inked(p.y - 0.19, aa));
		float d = sd_ell(p, vec2(0.98, 0.52), vec2(0.46, 0.17));
		d = min(d, sd_ell(p, vec2(1.3, 0.56), vec2(0.22, 0.2)));
		d = min(d, sd_ell(p, vec2(0.66, 0.52), vec2(0.2, 0.17)));
		d = min(d, sd_seg(p, vec2(1.42, 0.6), vec2(1.62, 0.52)) - 0.085);
		d = min(d, sd_seg(p, vec2(1.62, 0.52), vec2(1.75, 0.42)) - 0.052);
		d = min(d, sd_seg(p, vec2(1.3, 0.42), vec2(1.52, 0.28)) - 0.035);
		d = min(d, sd_seg(p, vec2(1.52, 0.28), vec2(1.68, 0.26)) - 0.022);
		d = min(d, sd_seg(p, vec2(1.22, 0.4), vec2(1.4, 0.23)) - 0.035);
		d = min(d, sd_seg(p, vec2(1.4, 0.23), vec2(1.55, 0.2)) - 0.022);
		d = min(d, sd_seg(p, vec2(0.62, 0.42), vec2(0.4, 0.31)) - 0.04);
		d = min(d, sd_seg(p, vec2(0.4, 0.31), vec2(0.24, 0.26)) - 0.022);
		d = min(d, sd_seg(p, vec2(0.72, 0.4), vec2(0.52, 0.25)) - 0.04);
		d = min(d, sd_seg(p, vec2(0.52, 0.25), vec2(0.36, 0.2)) - 0.022);
		d = min(d, min(sd_seg(p, vec2(0.5, 0.6), vec2(0.34, 0.76)), sd_seg(p, vec2(0.34, 0.76), vec2(0.23, 0.66))) - 0.013);
		float dap = smoothstep(0.35, 0.6, sin(p.x * 31.0 + sin(p.y * 17.0) * 2.0) * sin(p.y * 27.0 + p.x * 5.0));
		col = mix(col, mix(srgb(0.58, 0.28, 0.13), srgb(0.95, 0.92, 0.82), dap * inked(d + 0.035, aa)), inked(d, aa));
		float horn = max(abs(length(p - vec2(1.63, 0.73)) - 0.13) - 0.015, 1.63 - p.x);
		col = mix(col, srgb(0.95, 0.9, 0.7), inked(horn, aa));
		col = mix(col, vec3(0.01), inked(length(p - vec2(1.66, 0.52)) - 0.014, aa));
		// (the leaper: over its back, hands on it)
		float m = sd_seg(p, vec2(1.0, 0.79), vec2(1.14, 0.84)) - 0.04;
		m = min(m, sd_seg(p, vec2(1.0, 0.79), vec2(0.8, 0.83)) - 0.028);
		m = min(m, sd_seg(p, vec2(1.0, 0.77), vec2(0.8, 0.73)) - 0.028);
		m = min(m, sd_seg(p, vec2(1.14, 0.84), vec2(1.22, 0.72)) - 0.02);
		m = min(m, length(p - vec2(1.21, 0.86)) - 0.038);
		col = mix(col, srgb(0.62, 0.2, 0.1), inked(m, aa));
		col = mix(col, vec3(0.015), inked(sd_seg(p, vec2(1.23, 0.89), vec2(1.3, 0.8)) - 0.014, aa));
		// (the one behind it: standing, arms out)
		float w = sd_seg(p, vec2(0.13, 0.36), vec2(0.13, 0.62)) - 0.045;
		w = min(w, sd_seg(p, vec2(0.11, 0.36), vec2(0.09, 0.17)) - 0.028);
		w = min(w, sd_seg(p, vec2(0.15, 0.36), vec2(0.18, 0.17)) - 0.028);
		w = min(w, sd_seg(p, vec2(0.14, 0.58), vec2(0.3, 0.68)) - 0.02);
		w = min(w, length(p - vec2(0.13, 0.72)) - 0.045);
		col = mix(col, srgb(0.96, 0.93, 0.85), inked(w, aa));
		col = mix(col, srgb(0.2, 0.42, 0.75), inked(max(abs(p.y - 0.36) - 0.045, abs(p.x - 0.13) - 0.05), aa));
		col = mix(col, vec3(0.015), inked(sd_seg(p, vec2(0.1, 0.765), vec2(0.07, 0.6)) - 0.018, aa));
		// (its borders: blocks of colour in a row)
		float edge = max(inked(p.y - 0.15, aa) * inked(0.09 - p.y, aa), inked(0.85 - p.y, aa) * inked(p.y - 0.91, aa));
		float kk = mod(floor(p.x * 14.0), 3.0);
		col = mix(col, kk < 0.5 ? srgb(0.86, 0.6, 0.2) : (kk < 1.5 ? srgb(0.16, 0.3, 0.6) : srgb(0.93, 0.9, 0.8)), edge);
		framed(col, p, vec2(2.0, 1.0), aa);
	} else if (id == 3) {
		// Lilies (2 x 1): white flowers on red, green stems.
		vec2 p = vec2(uv.x * 2.0, uv.y);
		aa *= 2.0;
		col = srgb(0.6, 0.12, 0.09);
		float cell = floor(p.x / 0.4);
		float h1 = hash(vec3(cell, 3.0, 9.0));
		vec2 q = vec2(p.x - (cell + 0.5) * 0.4, p.y);
		float lean = (h1 - 0.5) * 0.08;
		float top = 0.62 + 0.14 * h1;
		float stem = sd_seg(q, vec2(0.0, 0.1), vec2(lean, top)) - 0.008;
		stem = min(stem, sd_seg(q, vec2(lean * 0.4, 0.38), vec2(0.1, 0.5)) - 0.006);
		stem = min(stem, sd_seg(q, vec2(lean * 0.3, 0.27), vec2(-0.1, 0.4 + 0.06 * h1)) - 0.006);
		float leaf = min(sd_ell(q, vec2(0.05, 0.2), vec2(0.014, 0.1)), sd_ell(q, vec2(-0.06, 0.18), vec2(0.014, 0.085)));
		col = mix(col, srgb(0.3, 0.5, 0.22), max(inked(stem, aa), inked(leaf, aa)));
		float fl = max(max(lily(q - vec2(lean, top), aa), lily(q - vec2(0.1, 0.5), aa)), lily(q - vec2(-0.1, 0.4 + 0.06 * h1), aa));
		col = mix(col, srgb(0.97, 0.95, 0.88), clamp(fl, 0.0, 1.0));
		col = mix(col, srgb(0.95, 0.6, 0.12), clamp(fl - 1.0, 0.0, 1.0));
		float gy = 0.13 + 0.02 * sin(p.x * 16.0);
		col = mix(col, srgb(0.85, 0.66, 0.32), inked(p.y - gy, aa));
		framed(col, p, vec2(2.0, 1.0), aa);
	} else if (id == 4) {
		// Figure-of-eight shields over a band of spirals (2 x 1).
		vec2 p = vec2(uv.x * 2.0, uv.y);
		aa *= 2.0;
		col = srgb(0.87, 0.67, 0.3);
		float bv = (p.y - 0.4) / 0.2;
		if (bv > 0.0 && bv < 1.0) {
			col = mix(srgb(0.94, 0.91, 0.82), srgb(0.16, 0.34, 0.66), spiral(vec2(fract(p.x / 0.2) - 0.5, bv - 0.5) * 2.0));
			col = mix(col, srgb(0.1, 0.07, 0.06), inked(min(bv, 1.0 - bv) * 0.2 - 0.012, aa));
		}
		vec2 q = vec2(p.x - (floor(p.x / 0.6667) + 0.5) * 0.6667, p.y);
		float d = min(length(q - vec2(0.0, 0.68)) - 0.15, length(q - vec2(0.0, 0.37)) - 0.19);
		float dap = smoothstep(0.3, 0.55, sin(p.x * 37.0 + sin(p.y * 23.0) * 2.0) * sin(p.y * 31.0 + p.x * 7.0));
		vec3 hide = mix(srgb(0.95, 0.92, 0.84), srgb(0.2, 0.13, 0.1), dap * inked(d + 0.03, aa));
		hide = mix(hide, srgb(0.86, 0.6, 0.2), inked(abs(q.x) - 0.018, aa));
		col = mix(col, hide, inked(d, aa));
		col = mix(col, srgb(0.1, 0.07, 0.06), inked(abs(d) - 0.01, aa));
		framed(col, p, vec2(2.0, 1.0), aa);
	} else if (id == 5) {
		// A banner (1 x 2): the double axe in gold on red, a gold border.
		vec2 p = vec2(uv.x, uv.y * 2.0);
		col = srgb(0.58, 0.07, 0.06) * (0.9 + 0.2 * sin(uv.x * 9.0 + uv.y * 3.0));
		float e = min(min(p.x, 1.0 - p.x), min(p.y, 2.0 - p.y));
		float g = inked(abs(e - 0.075) - 0.028, aa);
		vec2 q = p - vec2(0.5, 1.32);
		float axe = sd_seg(p, vec2(0.5, 0.52), vec2(0.5, 1.68)) - 0.028;
		float blade = max(max(length(q) - 0.36, abs(q.y) - 0.05 - 0.62 * abs(q.x)), 0.03 - abs(q.x));
		axe = min(axe, blade);
		axe = min(axe, length(p - vec2(0.5, 1.7)) - 0.05);
		g = max(g, inked(axe, aa));
		// (under it: a pair of horns)
		vec2 hq = vec2(abs(p.x - 0.5), p.y - 0.3);
		float hn = max(abs(length(hq - vec2(0.0, 0.2)) - 0.2) - 0.03, hq.y - 0.16);
		hn = max(hn, 0.06 - hq.x);
		hn = min(hn, max(abs(hq.y) - 0.03, hq.x - 0.2));
		g = max(g, inked(hn, aa));
		g = max(g, inked(abs(fract(p.x * 9.0) - 0.5) * 0.11 - 0.02, aa) * inked(p.y - 0.045, aa));   // (its fringe)
		gilt = g;
		col = mix(col, gilt_color, g);
	} else if (id == 6) {
		// A floor's medallion (1 x 1): a star in rings of spirals and dots, lapis round it.
		vec2 q = uv - 0.5;
		float r = length(q);
		float a = atan(q.y, q.x);
		col = srgb(0.12, 0.24, 0.5);
		float e = min(min(uv.x, 1.0 - uv.x), min(uv.y, 1.0 - uv.y));
		col = mix(col, srgb(0.55, 0.12, 0.08), inked(e - 0.035, aa));
		col = mix(col, srgb(0.93, 0.9, 0.8), inked(abs(e - 0.045) - 0.006, aa));
		vec2 cq = abs(q) - 0.41;
		col = mix(col, srgb(0.93, 0.9, 0.8), inked(length(cq) - 0.04, aa));
		col = mix(col, srgb(0.86, 0.6, 0.2), inked(length(cq) - 0.02, aa));
		if (r < 0.46) {
			col = srgb(0.55, 0.12, 0.08);
			float dots = length(vec2((fract(a / 6.2831853 * 24.0) - 0.5) * r * 0.2618, r - 0.43)) - 0.012;
			col = mix(col, srgb(0.93, 0.9, 0.8), inked(dots, aa));
		}
		if (r < 0.4) {
			float t = (r - 0.29) / 0.11;
			col = mix(srgb(0.94, 0.91, 0.82), srgb(0.16, 0.34, 0.66), spiral(vec2(fract(a / 6.2831853 * 18.0) - 0.5, t - 0.5) * 2.0) * step(0.0, t));
			col = mix(col, srgb(0.1, 0.07, 0.06), inked(abs(r - 0.4) - 0.004, aa));
		}
		if (r < 0.29) {
			col = srgb(0.14, 0.28, 0.56);
			col = mix(col, srgb(0.1, 0.07, 0.06), inked(abs(r - 0.29) - 0.004, aa));
			float sa = abs(fract(a / 6.2831853 * 8.0 + 0.5) - 0.5) * 2.0;    // (0 on a ray of the star .. 1 between two)
			float big = step(0.5, fract(a / 6.2831853 * 4.0 + 0.25));
			float reach = mix(0.27, 0.17, big);
			float star = r - 1.0 / mix(1.0 / reach, 1.0 / 0.07, sa);
			float side = step(0.5, fract(a / 6.2831853 * 8.0));
			float st = inked(star, aa);
			gilt = st * (1.0 - side);
			col = mix(col, mix(gilt_color, srgb(0.95, 0.93, 0.85), side), st);
			col = mix(col, srgb(0.55, 0.12, 0.08), inked(r - 0.035, aa));
			gilt *= 1.0 - inked(r - 0.035, aa);
		}
	} else if (id == 7) {
		// An awning's cloth: stripes.
		float k = mod(floor(uv.x * 9.0), 2.0);
		col = mix(srgb(0.6, 0.1, 0.07), srgb(0.93, 0.88, 0.74), k);
		col = mix(col, srgb(0.16, 0.34, 0.66), inked(abs(fract(uv.x * 9.0) - 0.5) - 0.06, aa * 9.0) * k);
		col *= 0.88 + 0.12 * sin(uv.y * 14.0);
	} else if (id == 8) {
		// An awning's cloth in the empire's colours: broad stripes of its accent on pale, a thin line between.
		float k = mod(floor(uv.x * 7.0), 2.0);
		col = mix(slot_color[3].rgb * 1.15, slot_color[2].rgb * 0.95, k);
		col = mix(col, slot_color[6].rgb, inked(abs(fract(uv.x * 7.0) - 0.5) - 0.07, aa * 7.0) * k);
		col *= 0.86 + 0.14 * sin(uv.y * 13.0);
	} else if (id == 9) {
		// A pebble floor's roundel (1 x 1) in the empire's colours: a star of sixteen rays in rings, a running
		// wave round it, a square border.
		vec2 q = uv - 0.5;
		float r = length(q);
		float a = atan(q.y, q.x) / 6.2831853;
		vec3 pale = slot_color[2].rgb, acc = slot_color[3].rgb, trim = slot_color[6].rgb, dark = slot_color[7].rgb * 3.0;
		col = pale * 0.92;
		float e = min(min(uv.x, 1.0 - uv.x), min(uv.y, 1.0 - uv.y));
		col = mix(col, acc, inked(abs(e - 0.035) - 0.016, aa));
		col = mix(col, dark, inked(abs(e - 0.065) - 0.004, aa));
		vec2 cq = abs(q) - 0.4;
		col = mix(col, trim, inked(length(cq) - 0.035, aa) * step(0.47, r));
		if (r < 0.46) {
			col = acc;
			float t = (r - 0.36) / 0.1;
			if (t > 0.0) {
				col = mix(pale, acc, wave(a * 20.0, t, aa * 10.0));
			}
			col = mix(col, dark, inked(abs(r - 0.46) - 0.005, aa));
			col = mix(col, dark, inked(abs(r - 0.36) - 0.004, aa));
		}
		if (r < 0.36) {
			col = pale;
			float sa = abs(fract(a * 16.0 + 0.5) - 0.5) * 2.0;
			float big = step(0.5, fract(a * 8.0 + 0.25));
			float reach = mix(0.33, 0.23, big);
			float star = r - 1.0 / mix(1.0 / reach, 1.0 / 0.09, sa);
			col = mix(col, mix(acc, trim, big), inked(star, aa));
			col = mix(col, trim, inked(r - 0.07, aa));
			col = mix(col, dark, inked(abs(r - 0.07) - 0.004, aa));
			col = mix(col, acc, inked(r - 0.035, aa));
		}
		float peb = hash(vec3(floor(uv * 90.0), 2.0));   // (its pebbles: each a little its own)
		col *= 0.86 + 0.22 * peb;
	}
	return vec4(col, gilt);
}

// The normal `nv` (the view's) bent by a pattern's height `h` (0..1 across the face at `pv`), `k` deep.
vec3 relief(vec3 nv, vec3 pv, float h, float k) {
	vec3 dpx = dFdx(pv), dpy = dFdy(pv);
	vec3 r1 = cross(dpy, nv), r2 = cross(nv, dpx);
	float det = dot(dpx, r1);
	vec3 g = (dFdx(h) * r1 + dFdy(h) * r2) * sign(det);
	return normalize(abs(det) * nv - k * g);
}

// --- Masonry in relief: a normal map made here from each pattern's height (m), by finite differences ----------
// (the height's slope across the face, at a step about a pixel wide - so it's as fine as the screen shows, no finer).

// Courses of blocks (`size`: a block's length and a course's height, m) - each course shifted its own way, each
// vertical joint pushed along by up to `jit` of a block: x how far to the nearest joint (m), y the block's own
// number, zw where in the block (0..1).
vec4 courses(vec2 uv, vec2 size, float jit, float salt) {
	float row = floor(uv.y / size.y);
	float x = uv.x / size.x + rl_hash3(vec3(row, salt, 1.0) + 0.5) + (rl_hash3(vec3(row, salt, 2.0) + 0.5) - 0.5) * 0.3;
	float c = floor(x);
	float b0 = c + (rl_hash3(vec3(c, row, salt) + 0.5) - 0.5) * jit;
	float b1 = c + 1.0 + (rl_hash3(vec3(c + 1.0, row, salt) + 0.5) - 0.5) * jit;
	float lo, hi;
	if (x < b0) {
		hi = b0;
		lo = c - 1.0 + (rl_hash3(vec3(c - 1.0, row, salt) + 0.5) - 0.5) * jit;
	} else if (x >= b1) {
		lo = b1;
		hi = c + 2.0 + (rl_hash3(vec3(c + 2.0, row, salt) + 0.5) - 0.5) * jit;
	} else {
		lo = b0;
		hi = b1;
	}
	float fy = uv.y / size.y - row;
	float gx = min(x - lo, hi - x) * size.x;
	float gy = min(fy, 1.0 - fy) * size.y;
	return vec4(min(gx, gy), rl_hash3(vec3(floor(lo * 64.0), row, salt + 9.0) + 0.5), (x - lo) / (hi - lo), fy);
}

// Cut stone's height (m, the wall's plane 0): each block proud of its joints, its arrises rounded and chipped
// (noise eating into its edges, more at its corners), tipped a little its own way, its face dressed unevenly and
// pitted; the joints' mortar sunk and gritty. `size`, `jit`: courses(); `fine` (0..1) how much of the
// millimetres to keep. info: x the joint (0..1), y the block's number, z where it's chipped (0..1).
float masonry(vec2 uv, vec2 size, float jit, float salt, float fine, out vec3 info) {
	vec4 b = courses(uv, size, jit, salt);
	vec3 n1 = rl_noise2(uv * 2.3 + salt);
	vec3 n2 = rl_noise2(uv * 9.0 + salt * 1.7);
	float corner = smoothstep(0.75, 0.98, max(abs(b.z - 0.5), abs(b.w - 0.5)) * 2.0);   // (its corners: chipped more)
	float chip = smoothstep(0.5, 0.85, n1.x * 0.6 + n2.x * 0.4 + corner * 0.25) * 0.03;
	float g = b.x - chip * 0.4;
	float joint = 1.0 - smoothstep(0.003, 0.009, b.x);
	float arris = smoothstep(0.0, 0.016 + chip, g - 0.003);   // (its edge rounded - broken back wider where chipped)
	vec2 t = vec2(rl_hash3(vec3(b.y * 97.0, 1.0, salt)), rl_hash3(vec3(b.y * 97.0, 2.0, salt))) - 0.5;
	float tilt = dot(t, (b.zw - 0.5) * size) * 0.014;
	float dressed = (n1.x - 0.5) * 0.009 + (n2.x - 0.5) * 0.004 * fine + (rl_noise2(uv * 23.0 + salt).x - 0.5) * 0.002 * fine;
	float grit = rl_noise2(uv * 41.0).x * 0.002 * fine;
	info = vec3(joint, b.y, (1.0 - arris) * step(0.004, chip) * (1.0 - joint));
	return mix(-0.01 + grit, 0.012 + tilt + dressed + grit * 0.5, arris);
}

// Mud brick and its mortar (the walls under their plaster - where it's fallen away): smaller, rougher, each its own
// clay. Like masonry().
float bricks(vec2 uv, float fine, out vec3 info) {
	vec4 b = courses(uv, vec2(0.36, 0.11), 0.25, 41.0);
	float n = rl_noise2(uv * 14.0).x;
	float g = b.x - n * 0.012;
	float joint = 1.0 - smoothstep(0.004, 0.012, g);
	info = vec3(joint, b.y, n);
	return mix(-0.008, 0.004 * b.y + (n - 0.5) * 0.004 * fine, smoothstep(0.0, 0.015, g));
}

// Many-sided blocks (Mycenae's): like masonry() - each block bulging, rough-hewn, its joints deep.
float cyclops_h(vec2 uv, float fine, out vec3 info) {
	vec2 pg = polygons(uv / 1.15);
	float d = pg.x * 1.15;
	vec3 n1 = rl_noise2(uv * 1.9 + pg.y * 31.0);
	float chip = smoothstep(0.5, 0.85, n1.x) * 0.05;
	float g = d - chip;
	float joint = 1.0 - smoothstep(0.01, 0.05, g);
	float bulge = sqrt(smoothstep(0.0, 0.45, g)) * 0.05;
	float hewn = (n1.x - 0.5) * 0.02 + (rl_noise2(uv * 8.0).x - 0.5) * 0.006 * fine;
	info = vec3(joint, pg.y, (1.0 - smoothstep(0.05, 0.12, d)) * step(0.01, chip) * (1.0 - joint));
	return mix(-0.025, bulge + hewn, smoothstep(0.0, 0.03, g));
}

// Plaster (a wall's lime): trowelled unevenly, faint hairline cracks; where it's fallen away (spalls - more near the
// ground) the bricks behind. x height (m), y spalled (0..1); info: bricks()'s.
vec2 plaster(vec2 uv, float up, float fine, out vec3 info) {
	vec3 a = rl_noise2(uv * vec2(0.9, 1.3) + 3.0);
	vec3 b = rl_noise2(uv * 2.6 + 7.0);
	float spall = smoothstep(0.715, 0.74, a.x * 0.75 + b.x * 0.25 + (1.0 - smoothstep(0.0, 1.8, up)) * 0.08);
	float trowel = (b.x - 0.5) * 0.004 + (rl_noise2(uv * 11.0).x - 0.5) * 0.0012 * fine + (rl_noise2(uv * 37.0).x - 0.5) * 0.0005 * fine;
	float hair = 0.0;
	if (a.x > 0.6 && fine > 0.02) {   // (hairline cracks, here and there - close)
		vec2 hw = uv * 3.1 + (vec2(rl_noise2(uv * 9.0 + 2.0).x, rl_noise2(uv * 9.0 + 5.0).x) - 0.5) * 0.35;   // (a crack's course: wandering)
		hair = (1.0 - smoothstep(0.0, 0.02, abs(rl_noise2(hw + 19.0).x - 0.5))) * smoothstep(0.6, 0.75, a.x) * 0.0015 * fine;
	}
	info = vec3(0.0);
	if (spall <= 0.0) {
		return vec2(trowel - hair, 0.0);   // (whole: no bricks to work out)
	}
	float bh = bricks(uv, fine, info);
	return vec2(mix(trowel - hair, -0.014 + bh, spall), spall);
}

void fragment() {
	int raw = int(COLOR.r * 255.0 + 0.5);
	int i = clamp(raw, 0, 13);
	if (raw == 21) {
		i = 0;   // (a painted wall: the plaster's)
	} else if (raw == 20) {
		i = 6;   // (the frieze: the trim's)
	} else if (raw >= 15) {
		i = 2;
	}
	float n = texture(noise_tex, v_obj * 0.22).r * 0.55 + texture(noise_tex, v_obj * 1.05).r * 0.3 + texture(noise_tex, v_obj * 4.6).r * 0.15;
	float tone = (raw == 15 || raw >= 21) ? 0.5 : COLOR.g;   // (those: something else in their green)
	vec3 mott = vec3((0.86 + 0.24 * n) * (0.93 + 0.14 * tone));
	vec3 c = slot_color[i].rgb * mott;
	int code = raw == 15 ? 0 : int((1.0 - COLOR.a) * 64.0 + 0.5);   // (built pieces: paint + 9 x wear)
	int pi = code % 9;
	int wear = code / 9;
	if (pi > 0 && (i == 0 || i == 2 || i == 9 || i == 10 || i == 11)) {
		c = paint_color[pi].rgb * mott;
	}
	float rough = slot_look[i].x + (n - 0.5) * 0.15;
	float metal = slot_look[i].y;
	float spec = 0.25;   // (plaster and stone: little of the sky mirrored - shaded sides not blue; still water: all of it)
	vec3 glow = vec3(0.0);
	float bh = 0.0;   // (relief: the pattern's height, how deep)
	float bk = 0.0;
	vec2 uv = face_uv(v_obj, v_n);
	bool top = abs(v_n.y) > 0.7;
	float px = max(fwidth(uv.x), fwidth(uv.y));     // (m a pixel across this face)
	float fine = 1.0 / (1.0 + px * px * 600.0);      // (fine lines fading with distance: no shimmer)
	if (raw == 15) {
		// A picture on its quad.
		vec2 puv = vec2(COLOR.g, COLOR.b);
		vec4 pic = picture(int((1.0 - COLOR.a) * 64.0 + 0.5), puv, max(fwidth(puv.x), fwidth(puv.y)) * 0.75);
		c = mix(pic.rgb, vec3(dot(pic.rgb, vec3(0.3, 0.5, 0.2))), 0.16) * (0.74 + 0.4 * n);   // (worn into its plaster)
		metal = pic.a * 0.6;
		rough = mix(0.8, 0.34, pic.a);
	} else if (raw == 16) {
		c = gilt_color * (0.78 + 0.4 * n);
		metal = 0.7;   // (not all mirror: gold in the shade too)
		rough = 0.28 + 0.2 * n;
	} else if (raw == 17) {
		float lit = 0.3 + 1.5 * lamp_lit;
		vec2 f = abs(fract(uv / 0.22) - 0.5);
		float pane = smoothstep(0.5, 0.44, max(f.x, f.y));   // (small panes in their leads)
		c = glass_color * 0.18 * pane;
		glow = glass_color * lit * (0.55 + 0.7 * n) * pane;
		rough = 0.12;
	} else if (raw == 18) {
		float m = texture(noise_tex, v_obj * 2.9).r;
		c = leaf_color * (0.35 + 1.35 * m) * (0.7 + 0.6 * COLOR.g);
		c = mix(c, c.grb * vec3(0.9, 1.1, 0.6), smoothstep(0.55, 0.8, texture(noise_tex, v_obj * 7.3).r) * 0.5);
		rough = 0.7;
	} else if (raw == 19) {
		vec3 petal = COLOR.g < 0.34 ? srgb(0.8, 0.16, 0.2) : (COLOR.g < 0.67 ? srgb(0.96, 0.93, 0.86) : srgb(0.93, 0.66, 0.16));
		float m = texture(noise_tex, v_obj * 9.0).r;
		c = mix(leaf_color * 1.2, petal, smoothstep(0.38, 0.5, m));
		rough = 0.7;
	} else if (raw == 22) {
		// Still water in a basin: dark and clear, the sky in it, faint ripples drifting (a cold world's: ice).
		float rip = texture(noise_tex, vec3(v_obj.xz * 0.55, game_time * 0.07)).r;
		if (COLOR.g > 0.5) {
			c = vec3(0.5, 0.63, 0.7) * (0.75 + 0.4 * n);
			rough = 0.22 + 0.3 * n;
		} else {
			c = mix(vec3(0.012, 0.045, 0.05), vec3(0.03, 0.1, 0.1), rip);
			rough = 0.03;
			spec = 0.9;
			bh = rip;
			bk = 0.05 * fine;
		}
	} else if (raw == 23) {
		// Packed earth, gravel, sand: speckled with small stones.
		float gr = texture(noise_tex, v_obj * 6.5).r;
		float st = smoothstep(0.62, 0.7, texture(noise_tex, v_obj * 17.0).r);
		c = mix(srgb(0.36, 0.27, 0.18), srgb(0.78, 0.7, 0.54), COLOR.g) * (0.7 + 0.35 * n + 0.25 * gr);
		c = mix(c, c * 1.35 + 0.02, st * 0.5);
		rough = 0.95;
		bh = gr + st;
		bk = 0.01 * fine;
	} else if (raw == 24) {
		// A lawn: kept grass, mottled, lighter where the blades catch the light (a cold world's: frosted gravel).
		float g1 = texture(noise_tex, v_obj * 0.35).r;
		float g2 = texture(noise_tex, v_obj * 9.0).r;
		if (COLOR.g > 0.5) {
			c = mix(srgb(0.55, 0.57, 0.6), srgb(0.86, 0.9, 0.94), g1) * (0.8 + 0.3 * g2);
			rough = 0.8;
		} else {
			c = mix(srgb(0.2, 0.33, 0.1), srgb(0.38, 0.5, 0.17), g1) * (0.7 + 0.5 * g2);
			c = mix(c, srgb(0.5, 0.5, 0.2), smoothstep(0.6, 0.8, texture(noise_tex, v_obj * 1.3).r) * 0.25);
			rough = 0.92;
		}
		bh = g2;
		bk = 0.012 * fine;
	} else if (raw == 20) {
		// The frieze: round beam ends in a row on the trim's red, pale lines over and under.
		float y = mod(v_obj.y - COLOR.b * 8.0 + 8.0, 8.0);
		if (!top) {
			float aa = px + 0.003;
			float d = length(vec2((fract(uv.x / 0.46) - 0.5) * 0.46, y - 0.15)) - 0.095;
			float disc = 1.0 - smoothstep(-aa, aa, d);
			c = mix(c * 0.8, slot_color[0].rgb * mott * 1.05, disc);
			c = mix(c, slot_color[7].rgb, (1.0 - smoothstep(0.0, aa, abs(d + 0.04) - 0.009)) * 0.7 * fine);
			c = mix(c, slot_color[2].rgb * mott, 1.0 - smoothstep(0.026, 0.026 + aa, min(y, 0.3 - y)));
			bh = disc;
			bk = 0.012 * fine;
		}
	} else if (raw == 21 && pi == 0 && !top) {
		// A painted wall, by the height over its storey's foot: the dado's running waves between red lines, the
		// field in the house's colour (COLOR.g: which), white under the cornice.
		float y = mod(v_obj.y - COLOR.b * 8.0 + 8.0, 8.0);
		int g8 = int(COLOR.g * 255.0 + 0.5);
		int scheme = g8 / 32;
		vec3 wm = mott * (0.95 + 0.1 * float(g8 % 32) / 31.0);
		float aa = px + 0.002;
		vec3 field = slot_color[0].rgb;
		if (scheme == 1 || scheme == 2) {
			field = mix(slot_color[3].rgb, slot_color[6].rgb, 0.3) * 1.3;          // (red ochre)
		} else if (scheme == 3) {
			field = slot_color[2].rgb;                                            // (lime white)
		} else if (scheme == 4) {
			field = mix(slot_color[5].rgb, slot_color[2].rgb, 0.6);               // (a blue wash)
		}
		vec3 white = slot_color[2].rgb;
		vec3 red = slot_color[3].rgb;
		c = field;
		c = mix(c, white, smoothstep(2.6 - aa, 2.6 + aa, y));
		c = mix(c, red, 1.0 - smoothstep(0.02, 0.02 + aa, abs(y - 2.74)));
		c = mix(c, srgb(0.86, 0.62, 0.2), 1.0 - smoothstep(0.016, 0.016 + aa, abs(y - 1.075)));
		if (y < 1.04) {
			float v = (y - 0.48) / 0.5;
			vec3 dado = mix(white, slot_color[5].rgb, max(wave(uv.x / 0.5, v, aa * 2.0), step(v, 0.0)));
			float edge = min(v, 1.0 - v) * 0.5;
			c = mix(dado, red, 1.0 - smoothstep(0.03, 0.03 + aa, edge));
		}
		c *= wm;
		rough = 0.82 + (n - 0.5) * 0.15;
	}
	vec2 hs = vec2(0.0);   // (masonry: its height's slope across and up the face - the normal bent by it, below)
	float es = clamp(px * 0.8, 0.002, 0.04);   // (the slope's step: about a pixel)
	vec3 inf;
	vec3 tmp;
	if (cyclopean > 0.5 && (i == 0 || i == 1) && raw < 15) {
		// Cyclopean: great many-sided blocks fitted together, each its own tone, bulging and rough-hewn, chipped,
		// deep joints.
		float h0 = cyclops_h(uv, fine, inf);
		hs = (vec2(cyclops_h(uv + vec2(es, 0.0), fine, tmp), cyclops_h(uv + vec2(0.0, es), fine, tmp)) - h0) / es;
		float own = inf.y;
		c *= (0.8 + 0.32 * own) * mix(vec3(1.0), vec3(1.05, 1.0, 0.92), fract(own * 7.0)) * (1.0 - 0.65 * inf.x);
		c = mix(c, c * 1.18 + 0.015, inf.z * 0.6);   // (fresh stone where it's chipped)
		rough = mix(rough, 1.0, inf.x);
	} else if (((i == 1 && ashlar > 0.5) || (i == 0 && ashlar > 1.5)) && raw < 15) {
		// Ashlar: courses 0.42 m high, blocks about 0.95 m (each its own length), each course shifted its own way -
		// their faces proud of the joints, tipped, chipped at the arrises, dressed unevenly; each block its own tone
		// and a little its own hue; the mortar sunk, paler, grimed.
		float h0 = masonry(uv, vec2(0.95, 0.42), 0.4, 3.0, fine, inf);
		hs = (vec2(masonry(uv + vec2(es, 0.0), vec2(0.95, 0.42), 0.4, 3.0, fine, tmp), masonry(uv + vec2(0.0, es), vec2(0.95, 0.42), 0.4, 3.0, fine, tmp)) - h0) / es;
		float own = inf.y;
		vec3 hue = mix(vec3(1.04, 1.0, 0.93), vec3(0.95, 0.98, 1.04), fract(own * 5.3));
		c *= (0.84 + 0.3 * own) * hue * (0.86 + 0.18 * rl_noise2(uv * 4.0 + own * 9.0).x + 0.1 * rl_noise2(uv * 17.0).x);
		c *= 1.0 - 0.12 * smoothstep(0.55, 0.8, rl_noise2(uv * vec2(6.0, 0.7) + 2.0).x);   // (weathering: streaks down it)
		vec3 mortar = mix(slot_color[i].rgb * 0.5, vec3(0.3, 0.28, 0.25), 0.35);
		c = mix(c, c * 1.15 + 0.012, inf.z * 0.5);
		c = mix(c, mortar * (0.8 + 0.3 * n), inf.x * (0.4 + 0.6 * fine));
		rough = mix(rough + (own - 0.5) * 0.12, 1.0, inf.x);
	} else if (i == 0 && !top && raw < 22 && raw != 20 && (raw == 0 || raw == 21) && ashlar < 1.5 && cyclopean < 0.5) {
		// Plaster: trowelled unevenly, hairline cracks; where it's fallen away, the mud bricks behind it.
		float y0 = max(v_obj.y, 0.0);
		vec2 h0 = plaster(uv, y0, fine, inf);
		hs = (vec2(plaster(uv + vec2(es, 0.0), y0, fine, tmp).x, plaster(uv + vec2(0.0, es), y0, fine, tmp).x) - h0.x) / es;
		vec3 clay = mix(srgb(0.48, 0.36, 0.26), srgb(0.62, 0.52, 0.4), inf.y) * (0.8 + 0.3 * inf.z);
		clay = mix(clay, slot_color[i].rgb * 0.55, inf.x * 0.8);
		c = mix(c, clay, h0.y);
		c *= 1.0 - 0.35 * smoothstep(0.3, 0.7, h0.y) * (1.0 - smoothstep(0.7, 1.0, h0.y));   // (the broken edge's shadow line)
		rough = mix(rough, 0.95, h0.y);
	} else if (raw == 5) {
		// The fresco band: running spirals, 0.5 m, between red borders.
		float base = COLOR.b * 8.0;
		float v = fract((mod(v_obj.y, 8.0) - base) / 0.5);
		float line = spiral(vec2(fract(uv.x / 0.5) - 0.5, v - 0.5) * 2.0);
		if (band_style > 0) {
			line = band_at(fract(uv.x / 0.5), clamp((v - 0.12) / 0.76, 0.0, 1.0)) * step(0.12, v) * step(v, 0.88);
		}
		c = mix(c, band_ink, line * 0.85);
		float border = 1.0 - smoothstep(0.06, 0.09, min(v, 1.0 - v));
		c = mix(c, slot_color[3].rgb, border);
	} else if (raw == 9) {
		// Wood: its grain, streaks along the (mostly level) beams.
		float gr = texture(noise_tex, vec3(uv.x * 0.17, uv.y * 5.5, (v_obj.x + v_obj.z) * 0.25)).r;
		c *= 0.82 + 0.3 * gr;
	} else if (pi == 0 && v_n.y > 0.7 && (raw == 2 || (raw == 11 && rich > 0.5))) {
		// Paving (the pale slot, seen from above): flagstones in rows, long ones, each its own tone, tipped and worn
		// at the edges, chipped; their joints (a rich town's: red plaster) sunk; the roofs (a rich town's): square
		// slabs.
		float sz = raw == 2 ? 1.2 : 0.95;
		vec2 size = vec2(sz * (raw == 2 ? 1.7 : 1.0), sz);
		float h0 = masonry(uv, size, raw == 2 ? 0.5 : 0.15, 5.0, fine, inf);
		hs = (vec2(masonry(uv + vec2(es, 0.0), size, raw == 2 ? 0.5 : 0.15, 5.0, fine, tmp), masonry(uv + vec2(0.0, es), size, raw == 2 ? 0.5 : 0.15, 5.0, fine, tmp)) - h0) / es;
		hs *= 0.7;
		float own = inf.y;
		c *= (0.84 + 0.28 * own) * mix(vec3(1.03, 1.0, 0.95), vec3(0.96, 0.99, 1.03), fract(own * 3.1));
		c = mix(c, c * 1.12 + 0.01, inf.z * 0.5);
		vec3 jc = rich > 0.5 && raw == 2 ? slot_color[6].rgb * 0.9 : c * 0.5;
		c = mix(c, jc, inf.x * 0.8 * (0.4 + 0.6 * fine));
		rough = mix(rough - 0.12 * own, 1.0, inf.x);
	} else if (rich > 0.5 && pi == 0 && raw == 10 && !top) {
		// A jar's painted bands (over its foot): dark slip low and high, a pale band with lines round its belly.
		float y = mod(v_obj.y - COLOR.b * 8.0 + 8.0, 8.0);
		float aa = px + 0.003;
		vec3 slip = slot_color[7].rgb * 2.5 + slot_color[6].rgb * 0.25;
		float dark = 1.0 - smoothstep(0.022, 0.022 + aa, abs(y - 0.2));
		dark = max(dark, 1.0 - smoothstep(0.014, 0.014 + aa, abs(y - 0.29)));
		float pale = 1.0 - smoothstep(0.085, 0.085 + aa, abs(y - 0.55));
		c = mix(c, slot_color[2].rgb * mott * 0.95, pale * 0.85);
		dark = max(dark, 1.0 - smoothstep(0.012, 0.012 + aa, abs(abs(y - 0.55) - 0.045)));
		c = mix(c, slip, dark * 0.9);
	}
	if (raw < 22) {
		c *= mix(0.72, 1.0, smoothstep(0.0, 1.6, v_obj.y));   // (grime splashed up from the ground)
	}
	if (wear > 0 && raw != 12 && raw != 14) {   // (worn: soot and grime, then cracks across it - more, wider, the worse it is)
		vec2 pg = polygons(face_uv(v_obj, v_n) / (0.55 - 0.1 * float(wear)) + vec2(float(i) * 3.1, 0.0));
		float crack = (1.0 - smoothstep(0.0, 0.012 + 0.012 * float(wear), pg.x)) * step(0.45 - 0.15 * float(wear), pg.y);
		float soot = texture(noise_tex, v_obj * 0.6).r;
		c *= 1.0 - 0.1 * float(wear) * (0.6 + soot);
		c = mix(c, vec3(0.02), crack * 0.85);
		rough = mix(rough, 1.0, 0.15 * float(wear));
	}
	if (raw == 12 || raw == 14) {   // (a flame: lit from within, flickering with the noise as it drifts; a town's by night)
		float fl = texture(noise_tex, v_obj * 2.0 + vec3(0.0, -game_time * 1.3, 0.0)).r;
		float lit = raw == 14 ? lamp_lit : 1.0;
		c = mix(vec3(0.035, 0.028, 0.02), vec3(0.02), lit);   // (out: dark oil)
		glow = glow_color * (2.2 + 2.4 * fl) * lit;
		rough = mix(0.25, 1.0, lit);
		metal = 0.0;
		bk = 0.0;
	}
	if (raw == 25) {   // (a lit window: lamplight within a room, warm and wavering - by night; by day folded away, vertex())
		float fl = texture(noise_tex, vec3(v_obj.xz * 0.4, game_time * 0.11)).r;
		c = vec3(0.03, 0.022, 0.015);
		glow = vec3(1.0, 0.46, 0.16) * (0.4 + 0.35 * COLOR.g) * (0.8 + 0.4 * fl) * lamp_lit;   // (not white: a room by oil light)
		rough = 1.0;
		metal = 0.0;
		spec = 0.0;
		bk = 0.0;
		hs = vec2(0.0);
	}
	if (bk > 0.0) {
		NORMAL = relief(NORMAL, VERTEX, bh, bk);
	}
	if (hs != vec2(0.0)) {
		// The masonry's normal map: its slope along the face's two directions (object space), to the view.
		vec3 tu = top ? vec3(1.0, 0.0, 0.0) : (abs(v_n.x) > abs(v_n.z) ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0));
		vec3 tv = top ? vec3(0.0, 0.0, 1.0) : vec3(0.0, 1.0, 0.0);
		vec3 go = (tu * hs.x + tv * hs.y) * (0.45 + 0.55 * fine);
		NORMAL = rl_bend(NORMAL, mat3(VIEW_MATRIX) * (MODEL_NORMAL_MATRIX * go));
	}
	ALBEDO = c;
	EMISSION = glow;
	ROUGHNESS = clamp(rough, 0.05, 1.0);
	METALLIC = metal;
	SPECULAR = spec;
}
