// The empires' looks (EmpireKit): ships' hulls, their insides, stations and
// their bays - one material for a whole model, each face's part of it by its
// vertex colour's red channel (zone = round(r * 16)):
//   0 main paint / stone   1 accent paint   2 dark iron   3 bright steel
//   4 a lamp (its blue channel: the empire's colour, red, green, white, an engine's blue; green: flashing)   5 a screen (its green or blue channel: which display - screens.gdshaderinc; 0: plain lit glass, still water)   6 the roundel (UV: the disc - the
//   empire's emblem)   7 a banner (UV: the cloth - the emblem on it)
//   8 pale leather   9 accent cloth (green channel 1: a carpet's border)
//   10 leaves   11 hazard stripes   12 the frieze (UV: along, across; green
//   channel: its repeats / 40)   13 gold trim   14 the second accent
// The colours and the devices are the empire's (parameters: an empire a
// material): `emblem` 0 the Minoan triskelion (its banner: the bull's head),
// 1 Athens' owl, 2 Sparta's lambda, 3 Mycenae's rosette, 4 Ionia's lyre,
// 5 the Cyclades' spiral, 6 the Sea Peoples' skull, 7 a plain star;
// `frieze` 0 the running wave, 1 the meander, 2 lambdas, 3 rosettes,
// 4 spirals, 5 teeth.
// Painted metal or cut stone worn by use: seams on a grid (`blocks`: each
// block its own tone - masonry), `marble`: veins; grime, chips, streaks; less
// of it all inside (`wear`). Both sides drawn: a hull's inner face (seen
// through an open door, a window) is dark bare metal.
// `zone_override` >= 0: every face that zone (other builders' meshes, no colours).
shader_type spatial;
render_mode cull_disabled;
#ifndef GAME_TIME_DECL
#define GAME_TIME_DECL
global uniform float game_time;   // (the world's clock: stops while the game is paused - TIME never does; scripts/core/game_clock.gd)
#endif
#include "res://shaders/world/lod_morph.gdshaderinc"
#include "res://shaders/world/screens.gdshaderinc"

uniform sampler3D noise_tex : filter_linear, repeat_enable;
uniform vec3 cream : source_color = vec3(0.80, 0.74, 0.62);     // (the main colour)
uniform vec3 red : source_color = vec3(0.46, 0.08, 0.06);       // (the accent)
uniform vec3 accent2 : source_color = vec3(0.1, 0.35, 0.4);
uniform vec3 iron : source_color = vec3(0.20, 0.20, 0.21);
uniform vec3 steel : source_color = vec3(0.62, 0.61, 0.60);
uniform vec3 gold : source_color = vec3(0.83, 0.62, 0.22);
uniform vec3 amber : source_color = vec3(1.0, 0.58, 0.2);       // (the lamps)
uniform vec3 screen : source_color = vec3(0.25, 0.65, 1.0);
uniform vec3 emblem_ground : source_color = vec3(0.46, 0.08, 0.06);
uniform vec3 emblem_ink : source_color = vec3(0.80, 0.74, 0.62);
uniform vec3 frieze_ground : source_color = vec3(0.80, 0.74, 0.62);
uniform vec3 frieze_ink : source_color = vec3(0.46, 0.08, 0.06);
uniform int emblem = 0;
uniform int frieze = 0;
uniform float wear = 1.0;
uniform float sunk = 0.0;           // (a wreck: weed, silt and crust grown over it, its paint bleached)
uniform float inside = 0.0;         // (1: no mirror metal - nothing to mirror in a closed room)
uniform float zone_override = -1.0;
uniform float panel = 2.2;          // m between seams
uniform float blocks = 0.0;         // (masonry: each block its own tone, deeper joints)
uniform float marble = 0.0;         // (veined stone)
uniform float plated = 0.0;         // (a ship's hull: its panels each a shade of their own, some split smaller, rivets along their seams)
uniform float glow = 1.0;
uniform float courses = 0.0;        // (m: a palace station's great stone courses, seen from kilometres off - their height; 0 none)
uniform float flood = 0.0;          // (a station's emblems, friezes and banners floodlit: seen on its unlit sides too)

varying vec3 v_obj;
#ifdef CUTAWAY
// (EmpireKit.cut_mat: a hull with a doorway into its insides - a box of its own space not drawn)
instance uniform vec3 cut_lo = vec3(0.0);
instance uniform vec3 cut_hi = vec3(0.0);
#endif
varying vec3 v_nrm;
varying vec4 v_col;

uniform float sway = 0.0;           // m: the banners' sway at their foot (UV.y 0 at the top: hung still there)

void vertex() {
	v_obj = VERTEX;
	v_nrm = NORMAL;
	v_col = COLOR;
	lod_morph(VERTEX, NORMAL, CUSTOM2, CUSTOM3, lod_select(MODEL_MATRIX, MAIN_CAM_INV_VIEW_MATRIX));   // (its level of detail sliding into the next: LodMorph)
	if (sway > 0.0 && abs((zone_override >= 0.0 ? zone_override : COLOR.r * 16.0) - 7.0) < 0.5) {
		float w = UV.y * UV.y;
		VERTEX += NORMAL * sin(game_time * 0.9 + VERTEX.x * 0.031 + VERTEX.z * 0.027 + UV.x * 1.3) * w * sway;
	}
}

float n3(vec3 p) {
	return texture(noise_tex, p).r;
}

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// Seams on a grid across the face's main plane: x 0 on a seam .. 1, y the block's own number.
vec2 seams(vec3 p, vec3 n) {
	vec3 a = abs(n);
	vec2 q = a.x > a.y && a.x > a.z ? p.zy : (a.y > a.z ? p.xz : p.xy);
	q /= panel;
	q.y *= 1.6;
	q.x += 0.5 * step(0.5, fract(floor(q.y) * 0.5)) * blocks;   // (masonry: every other course half a block along)
	vec2 f = abs(fract(q + 0.5) - 0.5) * panel;
	float d = min(f.x, f.y / 1.6);
	float far = smoothstep(0.01, 0.05, fwidth(q.x * panel));   // (too small to see: no seam - nor its shimmer)
	float w = mix(1.0, 2.2, blocks);
	return vec2(mix(smoothstep(0.012 * w, 0.035 * w, d), 1.0, far), hash2(floor(q + 0.5)));
}

// A ship's panels, over seams' grid: x how light this one is (about 1), y 0 on a fine seam or a rivet .. 1. Some panels
// split in two or in four, some with an inset hatch.
vec2 plating(vec3 p, vec3 n) {
	vec3 a = abs(n);
	vec2 q = a.x > a.y && a.x > a.z ? p.zy : (a.y > a.z ? p.xz : p.xy);
	q /= panel;
	q.y *= 1.6;
	float px = fwidth(q.x) * panel;
	float far = smoothstep(0.02, 0.07, px);
	vec2 id = floor(q + 0.5);
	vec2 c = fract(q + 0.5);
	float h = hash2(id + 3.7);
	float tone = hash2(id + 11.3);
	vec2 e = (0.5 - abs(c - 0.5)) * panel * vec2(1.0, 1.0 / 1.6);   // (m from the panel's edges)
	float line = 9.0;
	if (h < 0.3) {
		line = abs(c.x - 0.5) * panel;
		tone = hash2(id + 11.3 + vec2(step(0.5, c.x) * 0.37, 0.0));
	} else if (h < 0.5) {
		line = min(abs(c.x - 0.62) * panel, c.x < 0.62 ? abs(c.y - 0.5) * panel / 1.6 : 9.0);
		tone = hash2(id + 11.3 + vec2(step(0.62, c.x) * 0.37, step(0.5, c.y) * step(c.x, 0.62) * 0.71));
	} else if (h < 0.68) {
		line = abs(min(e.x, e.y) - 0.22);   // (an inset hatch)
	}
	float fine = smoothstep(0.006, 0.02, line);
	vec2 rv = vec2(abs(fract(c.x * 9.0) - 0.5) / 9.0 * panel, e.y - 0.09);
	float rivet = smoothstep(0.012, 0.02, length(rv)) ;
	return vec2(0.8 + 0.34 * tone, mix(min(fine, mix(0.55, 1.0, rivet)), 1.0, far));
}

// --- A room's fittings (inside): deck plates, wall panels, ceiling coffers - a height (m) over each face, `kind` 0 a wall,
// 1 a floor, 2 a ceiling; `q` its place on the face (m). `tone` that plate's own shade (about 1), `dark` 1 in a slot or a joint.
float room_h(vec2 q, int kind, out float tone, out float dark) {
	vec2 cell = kind == 0 ? vec2(panel, panel / 1.6) : (kind == 1 ? vec2(1.2, 1.2) : vec2(1.5, 0.75));
	vec2 id = floor(q / cell);
	vec2 c = q - id * cell;            // (m from its corner)
	vec2 m = c - cell * 0.5;           // (m from its middle)
	vec2 e2 = min(c, cell - c);
	float e = min(e2.x, e2.y);
	float k = hash2(id + float(kind) * 17.3 + 2.1);
	tone = 0.86 + 0.28 * hash2(id + 8.9);
	dark = 0.0;
	float h;
	if (kind == 1) {
		h = 0.004 * smoothstep(0.004, 0.012, e);
		dark = 1.0 - smoothstep(0.003, 0.008, e);
		vec2 bolt = vec2(e2 - 0.055);
		h += 0.003 * smoothstep(0.014, 0.01, length(bolt));
		if (k < 0.42 && e > 0.1) {     // (tread: lugs, each other one across)
			vec2 g = q / 0.075;
			vec2 gi = floor(g);
			vec2 f = fract(g) - 0.5;
			f = mod(gi.x + gi.y, 2.0) < 1.0 ? vec2(f.x + f.y, f.x - f.y) : vec2(f.x - f.y, f.x + f.y);
			h += 0.004 * smoothstep(1.0, 0.7, length(f * vec2(1.5, 4.6)));
		} else if (k > 0.88) {         // (a grating)
			vec2 g = abs(fract(vec2(q.x / 0.06, q.y / 0.3)) - 0.5);
			float slot = smoothstep(0.34, 0.28, g.x) * smoothstep(0.46, 0.43, g.y) * step(0.12, e);
			h -= 0.012 * slot;
			dark = max(dark, slot * 0.9);
		}
		return h;
	}
	if (kind == 2) {
		h = 0.03 * smoothstep(0.02, 0.055, e);
		dark = 1.0 - smoothstep(0.012, 0.03, e);
		if (k < 0.3) {                 // (louvres)
			float in_ = step(abs(m.x), cell.x * 0.5 - 0.14) * step(abs(m.y), cell.y * 0.5 - 0.13);
			float s = fract(q.y / 0.055);
			h += in_ * (0.022 * s - 0.02);
			dark = max(dark, in_ * smoothstep(0.35, 0.1, s) * 0.85);
		} else if (k < 0.62) {         // (a recessed field)
			h -= 0.02 * smoothstep(0.13, 0.165, e);
		} else {
			h -= 0.012 * smoothstep(0.02, 0.012, abs(m.x));   // (two halves)
		}
		return h;
	}
	h = 0.012 * smoothstep(0.012, 0.034, e);
	dark = 1.0 - smoothstep(0.006, 0.016, e);
	if (k < 0.34) {                    // (an inset field, its frame proud)
		h -= 0.012 * smoothstep(0.15, 0.175, e);
	} else if (k < 0.46) {             // (a vent: slats in a frame)
		vec2 a = abs(m) - vec2(0.36, 0.2);
		float in_ = step(max(a.x, a.y), 0.0);
		float fr = smoothstep(0.035, 0.025, abs(max(a.x, a.y) - 0.02));
		float s = fract(q.y / 0.05);
		h += fr * 0.01 + in_ * (0.016 * s - 0.014);
		dark = max(dark, in_ * smoothstep(0.4, 0.1, s) * 0.9);
	} else if (k < 0.7) {              // (two plates, lapped)
		float s = m.x - cell.x * 0.12;
		h += 0.007 * smoothstep(-0.008, 0.008, s);
		dark = max(dark, 0.7 * smoothstep(0.008, 0.003, abs(s + 0.004)));
	} else {                           // (an access hatch: its groove, a latch)
		vec2 a = abs(m) - vec2(0.42, 0.3);
		float d = length(max(a, 0.0)) + min(max(a.x, a.y), 0.0) - 0.05;
		h -= 0.008 * smoothstep(0.012, 0.004, abs(d));
		dark = max(dark, 0.7 * smoothstep(0.01, 0.003, abs(d)));
		vec2 la = abs(m - vec2(0.36, 0.0)) - vec2(0.018, 0.07);
		h += 0.012 * smoothstep(0.006, 0.0, max(la.x, la.y));
	}
	h += 0.004 * smoothstep(0.016, 0.011, length(e2 - 0.07));   // (a screw at each corner)
	return h;
}

// The great courses of a palace's walls: long blocks of uneven length, `h` m high, each its own tone, dark joints between:
// how light this one is. Faded to its mean where a block's too small to see.
float coursed(vec3 p, vec3 n, float h) {
	vec3 a = abs(n);
	vec2 q = a.y > 0.8 ? p.xz : vec2(a.x > a.z ? p.z : p.x, p.y);
	q /= vec2(h * 2.3, h);
	float row = floor(q.y);
	q.x += hash2(vec2(row, 3.1)) * 7.0;
	q.x *= 0.75 + 0.5 * hash2(vec2(row, 9.7));
	vec2 id = floor(q);
	vec2 c = fract(q);
	float tone = hash2(id);
	if (tone > 0.72) {   // (some blocks two halves)
		tone = hash2(id + step(0.5, c.x) * 0.37);
		c.x = fract(c.x * 2.0);
		q.x *= 2.0;
	}
	vec2 px = max(fwidth(q), vec2(1e-4));
	vec2 e = min(c, 1.0 - c);
	vec2 w = vec2(0.006, 0.015);
	vec2 j = smoothstep(w, w + px * 1.2, e);
	float far = smoothstep(0.25, 0.7, max(px.x, px.y));
	return mix((0.82 + 0.3 * tone) * mix(0.74, 1.0, min(j.x, j.y)), 0.95, far);
}

// Windows by the metre, in storeys: x how lit, y 1 on a pane, z the stone between them (a pier every third window, a sill
// under each storey), w the red beam over it (kind: 0.25 warm, 0.5 fewer - teal, no stone, 0.75 tall slits, no stone).
vec4 panes(vec3 p, vec3 n, float kind) {
	vec3 a = abs(n);
	vec2 q = a.y > 0.8 ? p.xz : vec2(a.x > a.z ? p.z : p.x, p.y);
	bool tall = kind > 0.65;
	bool teal = kind > 0.4 && !tall;
	q /= tall ? vec2(7.0, 30.0) : vec2(5.5, 14.0);
	vec2 px = max(fwidth(q), vec2(1e-4));
	vec2 id = floor(q);
	vec2 f = fract(q);
	vec2 c = abs(f - vec2(0.5, 0.46));
	vec2 s = tall ? vec2(0.2, 0.42) : vec2(0.31, 0.3);
	vec2 in_ = smoothstep(s + px * 0.6, s - px * 0.6, c);
	float pane = in_.x * in_.y;
	float stone = 0.0;
	float beam = 0.0;
	if (!tall && !teal) {
		float k = mod(id.x, 4.0);
		float pier = step(2.5, k);
		stone = max(pier, 1.0 - smoothstep(0.09, 0.09 + px.y, f.y));
		beam = smoothstep(0.84 - px.y, 0.84, f.y);
		pane *= 1.0 - pier;
		stone *= 1.0 - beam;
	}
	float bar = smoothstep(0.0, 0.05 + px.x, abs(c.x - 0.0)) * smoothstep(0.0, 0.02 + px.y, abs(f.y - 0.56));   // (the glazing's bars)
	float room = hash2(vec2(floor(id.x / 4.0), id.y) + 5.0);
	float lit = step(teal ? 0.6 : 0.36, hash2(id) * 0.35 + room * 0.65) * (0.4 + 0.7 * hash2(id + 21.0)) * mix(0.35, 1.0, bar) * (0.65 + 0.6 * (1.0 - f.y));
	float far = smoothstep(0.35, 1.0, max(px.x, px.y));
	return mix(vec4(lit * pane, pane, stone, beam), tall ? vec4(0.1, 0.3, 0.0, 0.0) : (teal ? vec4(0.04, 0.3, 0.0, 0.0) : vec4(0.07, 0.25, 0.32, 0.15)), far);
}

float seg(vec2 p, vec2 a, vec2 b, float w) {
	vec2 pa = p - a, ba = b - a;
	float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
	return 1.0 - smoothstep(w, w * 1.15, length(pa - ba * h));
}

float ring(vec2 p, float r, float w) {
	return 1.0 - smoothstep(w, w * 1.2, abs(length(p) - r));
}

// The triskelion: three spirals round the middle.
float triskelion(vec2 p) {
	float r0 = length(p);
	float ink = 0.0;
	float best = 9.0;
	vec2 bq = vec2(0.0);
	for (int k = 0; k < 3; k++) {
		float a = 1.5708 + float(k) * 2.0944;
		vec2 c = vec2(cos(a), sin(a)) * 0.33;
		vec2 q = p - c;
		float d = length(q);
		if (d < best) { best = d; bq = q; }
	}
	if (best < 0.3) {
		float a = atan(bq.y, bq.x);
		float t = (best / 0.075 - a / 6.2832);
		float line = abs(fract(t) - 0.5);
		ink = max(ink, smoothstep(0.24, 0.3, line) * smoothstep(0.3, 0.26, best));
	}
	float a0 = atan(p.y, p.x);
	float arm = abs(fract(a0 / 2.0944 + r0 * 0.9) - 0.5);
	ink = max(ink, smoothstep(0.43, 0.47, arm) * smoothstep(0.2, 0.05, r0));
	return ink;
}

// A wreath round the rim: leaves in pairs (Athens', Sparta's laurel).
float laurel(vec2 p, float r, float from, float to) {
	float a = atan(p.y, p.x);
	float t = (a + 3.14159) / 6.2832;
	if (t < from || t > to) return 0.0;
	float k = fract(t * 26.0) - 0.5;
	float d = abs(length(p) - r) - 0.05 * (1.0 - abs(k) * 2.0);
	return 1.0 - smoothstep(0.0, 0.012, d);
}

// The emblem in the unit disc (p: -1..1, y up): 1 where its ink is.
float device(vec2 p) {
	float ink = 0.0;
	if (emblem == 0) {
		ink = triskelion(p);
	} else if (emblem == 1) {
		// (the owl: a body, a round head, great eyes, ear tufts, a beak; a laurel round it)
		vec2 b = (p - vec2(0.0, -0.2)) / vec2(0.27, 0.36);
		ink = step(dot(b, b), 1.0);
		ink = max(ink, step(length(p - vec2(0.0, 0.22)), 0.27));
		ink = max(ink, seg(p, vec2(-0.2, 0.36), vec2(-0.27, 0.56), 0.05));
		ink = max(ink, seg(p, vec2(0.2, 0.36), vec2(0.27, 0.56), 0.05));
		vec2 e = vec2(abs(p.x) - 0.115, p.y - 0.25);
		ink *= 1.0 - step(length(e), 0.095);
		ink = max(ink, step(length(e), 0.045));
		ink *= 1.0 - seg(p, vec2(0.0, 0.2), vec2(0.0, 0.08), 0.03);
		ink *= 1.0 - seg(vec2(abs(p.x), p.y), vec2(0.1, -0.1), vec2(0.2, -0.42), 0.012);   // (the wings' edges)
		ink = max(ink, laurel(p, 0.74, 0.05, 0.95));
	} else if (emblem == 2) {
		// (the lambda, a laurel under it)
		vec2 q = vec2(abs(p.x), p.y);
		ink = seg(q, vec2(0.0, 0.5), vec2(0.36, -0.36), 0.085);
		ink = max(ink, laurel(p, 0.72, 0.55, 0.95));
	} else if (emblem == 3) {
		// (the rosette: eight petals round a boss)
		float r = length(p);
		float a = atan(p.y, p.x);
		float petal = 0.28 + 0.4 * pow(abs(cos(a * 4.0)), 0.6);
		ink = step(r, petal) * step(0.16, r);
		ink *= 1.0 - (1.0 - smoothstep(0.0, 0.05, abs(sin(a * 4.0)))) * step(0.2, r);
		ink = max(ink, step(r, 0.11));
		ink = max(ink, ring(p, 0.8, 0.03));
	} else if (emblem == 4) {
		// (the lyre: two arms curving up from a sound box, a yoke, its strings)
		vec2 q = vec2(abs(p.x), p.y);
		float arm = ring(q - vec2(0.12, 0.0), 0.3, 0.045) * step(-0.15, p.y) * step(0.12, q.x);
		ink = arm;
		ink = max(ink, seg(p, vec2(-0.42, 0.34), vec2(0.42, 0.34), 0.04));
		vec2 box = (p - vec2(0.0, -0.3)) / vec2(0.3, 0.2);
		ink = max(ink, step(dot(box, box), 1.0));
		float strings = step(abs(fract(p.x * 9.0 + 0.5) - 0.5), 0.12) * step(abs(p.x), 0.2) * step(-0.2, p.y) * step(p.y, 0.34);
		ink = max(ink, strings);
		ink = max(ink, seg(p, vec2(0.0, -0.5), vec2(0.0, -0.62), 0.05));
	} else if (emblem == 5) {
		// (the spiral, wound out from the middle)
		float r = length(p);
		float a = atan(p.y, p.x);
		float t = r / 0.2 - a / 6.2832;
		ink = (1.0 - smoothstep(0.16, 0.22, abs(fract(t) - 0.5))) * step(r, 0.78);
		ink = max(ink, step(r, 0.07));
	} else if (emblem == 6) {
		// (the skull over crossed bones)
		vec2 q = vec2(abs(p.x), p.y);
		float bones = max(seg(p, vec2(-0.55, -0.5), vec2(0.55, 0.3), 0.06), seg(p, vec2(0.55, -0.5), vec2(-0.55, 0.3), 0.06));
		bones = max(bones, step(length(q - vec2(0.57, 0.33)), 0.09));
		bones = max(bones, step(length(q - vec2(0.57, -0.53)), 0.09));
		vec2 c = (p - vec2(0.0, 0.14)) / vec2(0.36, 0.33);
		float skull = step(dot(c, c), 1.0);
		skull = max(skull, step(abs(p.x), 0.2) * step(-0.36, p.y) * step(p.y, 0.0));
		skull *= 1.0 - step(length((q - vec2(0.15, 0.12)) / vec2(0.1, 0.11)), 1.0);
		skull *= 1.0 - seg(p, vec2(0.0, -0.02), vec2(0.0, -0.1), 0.035);
		skull *= 1.0 - step(abs(fract(p.x * 7.0) - 0.5), 0.1) * step(p.y, -0.22) * step(-0.36, p.y);
		ink = max(bones * (1.0 - step(dot(c * 0.9, c * 0.9), 1.0)), skull);
	} else {
		// (a plain star of eight points)
		float r = length(p);
		float a = atan(p.y, p.x);
		ink = step(r, 0.3 + 0.38 * pow(abs(cos(a * 4.0)), 3.0));
		ink = max(ink, ring(p, 0.8, 0.03));
	}
	return clamp(ink, 0.0, 1.0);
}

// The bull's head (the Minoans' banner).
float bull(vec2 p) {
	vec2 f = p - vec2(0.0, 0.02);
	float w = mix(0.17, 0.1, clamp((f.y + 0.1) / 0.3, 0.0, 1.0));
	float face = step(abs(f.x), w) * step(-0.12, f.y) * step(f.y, 0.2);
	face = max(face, step(length((f - vec2(0.0, 0.2)) / vec2(0.1, 0.06)), 1.0));
	vec2 h = p - vec2(0.0, -0.06);
	float rr = length(h);
	float horns = step(0.2, rr) * step(rr, 0.26) * step(h.y, -0.02) * step(0.12, abs(h.x));
	float ears = step(length((abs(p - vec2(0.0, -0.07)) - vec2(0.2, 0.0)) / vec2(0.07, 0.035)), 1.0);
	float eyes = step(length(abs(p - vec2(0.0, 0.0)) - vec2(0.075, 0.0)), 0.025);
	float nose = step(length(abs(p - vec2(0.0, 0.23)) - vec2(0.04, 0.0)), 0.018);
	return max(max(face, horns), ears) * (1.0 - max(eyes, nose));
}

// A banner (uv: 0..1 across, 0 at the top): the emblem on it, a band at its foot, an edge.
float banner(vec2 uv) {
	float ink;
	if (emblem == 0) {
		ink = bull((uv - vec2(0.5, 0.42)) * vec2(1.0, 1.45));
	} else {
		ink = device((uv - vec2(0.5, 0.4)) * vec2(2.6, -3.9));
	}
	float wave = step(0.8, uv.y) * step(uv.y, 0.92) * step(abs(uv.y - 0.86 - 0.035 * sin(uv.x * 25.0)), 0.025);
	float edge = step(uv.x, 0.04) + step(0.96, uv.x) + step(0.97, uv.y) + step(uv.y, 0.02);
	return clamp(ink + wave + edge, 0.0, 1.0);
}

// The frieze (x: along, in repeats; y: 0 at its foot .. 1): 1 where its ink is.
float frieze_at(float x, float y) {
	float ink = 0.0;
	if (frieze == 0) {
		// (the running wave: crests curling over, a band under them)
		float crest = 0.42 + 0.2 * sin(6.2832 * (x - 0.25));
		ink = step(y, crest) * step(0.14, y);
		vec2 c = vec2(fract(x + 0.12), y) - vec2(0.5, 0.56);
		float rr = length(c * vec2(1.0, 1.3));
		ink = clamp(ink + step(0.1, rr) * step(rr, 0.2) * step(c.x + c.y * 0.3, 0.12), 0.0, 1.0);
		ink = max(ink, step(y, 0.08));
	} else if (frieze == 1) {
		// (the meander: a key turning in on itself, lines above and below)
		vec2 q = vec2(x, y);
		ink = step(y, 0.1) + step(0.9, y);
		ink += step(0.08, q.x) * step(q.x, 0.2) * step(0.22, y) * step(y, 0.78);
		ink += step(0.08, q.x) * step(q.x, 0.8) * step(0.66, y) * step(y, 0.78);
		ink += step(0.68, q.x) * step(q.x, 0.8) * step(0.36, y) * step(y, 0.78);
		ink += step(0.38, q.x) * step(q.x, 0.8) * step(0.36, y) * step(y, 0.48);
		ink += step(0.38, q.x) * step(q.x, 0.5) * step(0.22, y) * step(y, 0.48);
		ink += step(0.22, y) * step(y, 0.34) * (step(0.38, q.x) + step(q.x, 0.2));   // (on into the next key)
	} else if (frieze == 2) {
		// (lambdas in a row between two lines)
		vec2 q = vec2(abs(x - 0.5), y);
		ink = seg(q, vec2(0.0, 0.76), vec2(0.26, 0.24), 0.06);
		ink = max(ink, step(y, 0.1) + step(0.9, y));
	} else if (frieze == 3) {
		// (rosettes in a row)
		vec2 q = vec2(x - 0.5, y - 0.5) * 2.0;
		float r = length(q);
		float a = atan(q.y, q.x);
		ink = step(r, 0.34 + 0.34 * pow(abs(cos(a * 4.0)), 0.7)) * step(0.2, r);
		ink = max(ink, step(r, 0.13));
		ink = max(ink, step(y, 0.08) + step(0.92, y));
	} else if (frieze == 4) {
		// (spirals in a row, joined)
		vec2 q = vec2(x - 0.5, y - 0.5) * 2.0;
		float r = length(q);
		float a = atan(q.y, q.x);
		ink = (1.0 - smoothstep(0.14, 0.2, abs(fract(r / 0.34 - a / 6.2832) - 0.5))) * step(r, 0.78);
		ink = max(ink, step(abs(y - 0.5), 0.05) * step(0.78, r));
	} else {
		// (teeth: a jagged row)
		ink = step(y, 0.15 + 0.7 * abs(fract(x) - 0.5) * 2.0);
	}
	return clamp(ink, 0.0, 1.0);
}

void fragment() {
#ifdef CUTAWAY
	if (all(greaterThan(v_obj, cut_lo)) && all(lessThan(v_obj, cut_hi))) {
		discard;
	}
#endif
	int zone = int(round((zone_override >= 0.0 ? zone_override : v_col.r * 16.0)));
	vec3 p = v_obj;
	float big = n3(p * 0.045);
	float mid = n3(p * 0.21 + vec3(7.1));
	float fine = n3(p * 1.3 + vec3(2.3));
	float grain = n3(p * 5.0);
	vec3 col = cream;
	float rough = 0.55;
	float met = 0.0;
	vec3 emit = vec3(0.0);
	bool painted = false;
	if (zone == 0 || zone == 1 || zone == 14) {
		painted = true;
		col = zone == 0 ? cream : (zone == 1 ? red : accent2);
		col *= 0.88 + 0.24 * mid;
		rough = 0.5 + 0.2 * fine;
	} else if (zone == 2) {
		col = iron * (0.75 + 0.5 * mid);
		rough = 0.35 + 0.35 * fine;
		met = 0.75;
		if (courses > 0.0 && zone_override < 0.0 && v_col.g > 0.1) {
			vec4 w = panes(p, v_nrm, v_col.g);
			vec3 lc = v_col.g > 0.4 && v_col.g < 0.6 ? vec3(0.25, 0.8, 1.0) : mix(amber, vec3(1.0, 0.75, 0.4), 0.3);
			col = mix(col * 0.8, vec3(0.03, 0.035, 0.05), w.y);
			rough = mix(rough, 0.15, w.y);
			emit = lc * w.x * 1.7 * glow;
			col = mix(mix(col, cream * (0.8 + 0.24 * mid), w.z), red * (0.88 + 0.24 * mid), w.w);
			met *= 1.0 - max(max(w.z, w.w), w.y * 0.8);
			rough = mix(rough, 0.6, max(w.z, w.w));
		}
	} else if (zone == 3) {
		col = steel * (0.85 + 0.25 * fine);
		rough = 0.22 + 0.2 * mid;
		met = 0.95;
	} else if (zone == 13) {
		col = gold * (0.8 + 0.3 * fine);
		rough = 0.24 + 0.2 * mid;
		met = mix(0.95, 0.45, max(plated, step(0.001, courses)));   // (a ship's: gilded paint - bright in space, with nothing round it to mirror)
	} else if (zone == 4) {
		// (a lamp: the empire's colour - or by its blue channel a port light, a starboard one, white, an
		// engine's blue; its green channel > 0: a beacon, flashing - the value its place in the beat)
		vec3 lamp = amber;
		float tone = zone_override >= 0.0 ? 0.0 : v_col.b;     // (another builder's mesh, one zone all over: no colours of its own)
		float flash = zone_override >= 0.0 ? 0.0 : v_col.g;
		if (tone > 0.875) {
			lamp = vec3(0.35, 0.7, 1.0);
		} else if (tone > 0.625) {
			lamp = vec3(1.0, 0.97, 0.9);
		} else if (tone > 0.375) {
			lamp = vec3(0.1, 1.0, 0.3);
		} else if (tone > 0.125) {
			lamp = vec3(1.0, 0.08, 0.05);
		}
		lamp = mix(lamp, vec3(1.0, 0.86, 0.68), inside * step(tone, 0.125) * 0.4);   // (a room's own: warm white)
		float lit = 1.0;
		if (flash > 0.004) {
			float beat = fract(game_time * 0.65 + flash * 3.7);
			lit = 0.06 + 2.2 * (smoothstep(0.0, 0.02, beat) * (1.0 - smoothstep(0.07, 0.12, beat)));
		}
		col = lamp;
		emit = lamp * 3.2 * glow * lit;
		rough = 0.3;
	} else if (zone == 5) {
		float pick = zone_override >= 0.0 ? 0.0 : max(v_col.g, v_col.b);
		if (pick > 0.03) {
			col = vec3(0.012, 0.01, 0.009);
			emit = screen_light(UV, pick, game_time) * glow;
			rough = 0.16;
		} else {
			float lap = n3(v_obj * 0.35 + vec3(game_time * 0.03, game_time * 0.02, 0.0)) * n3(v_obj * 0.9 - vec3(0.0, game_time * 0.05, game_time * 0.03));
			col = vec3(0.02, 0.04, 0.06);
			emit = screen * (0.22 + 1.5 * lap * lap) * glow;
			rough = 0.08;
		}
		met = 0.0;
	} else if (zone == 6) {
		vec2 q = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y * 2.0);
		float r0 = length(q);
		float ink = device(q / 0.82) * step(r0, 0.8);
		float rim = smoothstep(0.84, 0.86, r0) * (1.0 - smoothstep(0.93, 0.95, r0));
		painted = true;
		col = mix(emblem_ground, emblem_ink, max(ink, rim)) * (0.88 + 0.24 * mid);
		rough = 0.5;
	} else if (zone == 7) {
		float ink = banner(UV);
		col = mix(red * 0.9, mix(cream, gold, 0.35), ink);
		col *= 0.8 + 0.3 * grain;   // (the weave)
		rough = 0.85;
	} else if (zone == 8) {
		col = vec3(0.86, 0.8, 0.7) * (0.8 + 0.3 * fine) * (0.92 + 0.08 * grain);
		rough = 0.45 + 0.2 * fine;
	} else if (zone == 9) {
		col = red * 1.05 * (0.85 + 0.2 * grain);
		rough = 0.8;
		if (v_col.g > 0.5) {
			// (a border: two gold lines, a row of squares between them)
			vec2 e = min(UV, 1.0 - UV) * vec2(1.0, 4.0);
			float d = min(e.x, e.y);
			float along = e.x < e.y ? UV.y * 4.0 : UV.x;
			float lines = step(0.03, d) * step(d, 0.045) + step(0.13, d) * step(d, 0.145);
			float sq = step(0.065, d) * step(d, 0.11) * step(0.5, fract(along * 7.0));
			col = mix(col, vec3(0.8, 0.62, 0.34), clamp(lines + sq, 0.0, 1.0));
		}
	} else if (zone == 10) {
		col = vec3(0.12, 0.3, 0.08) * (0.7 + 0.6 * fine);
		if (courses > 0.0) {   // (a palace's gardens, seen from far: olive, light and dark in clumps)
			col = mix(vec3(0.05, 0.1, 0.025), vec3(0.14, 0.2, 0.06), smoothstep(0.35, 0.65, mid * 0.6 + big * 0.4));
			rough = 0.85;
		}
		rough = 0.6;
	} else if (zone == 12) {
		float reps = max(1.0, round(v_col.g * 40.0));
		float ink = frieze_at(fract(UV.x * reps), 1.0 - UV.y);
		painted = true;
		col = mix(frieze_ground, frieze_ink, ink) * (0.88 + 0.24 * mid);
		rough = 0.5;
	} else if (zone == 15) {
		// (wood: the grain's rings along it, warped; a satin varnish)
		float w = n3(p * vec3(0.08, 0.6, 0.6));
		float ring = fract((p.z + p.y * 0.6) * 9.0 + w * 2.2);
		float fib = n3(p * vec3(0.4, 14.0, 14.0));
		col = mix(vec3(0.26, 0.13, 0.06), vec3(0.40, 0.23, 0.11), smoothstep(0.3, 0.7, ring) * 0.6 + fib * 0.4) * (0.92 + 0.16 * mid);
		rough = 0.32 + 0.15 * grain;
	} else if (zone == 11) {
		float s = step(0.5, fract((p.x + p.z) * 2.5));
		col = mix(vec3(0.05), vec3(0.9, 0.7, 0.1), s);
		rough = 0.6;
	}
	bool fitted = inside > 0.5 && FRONT_FACING && blocks < 0.5 && (zone == 2 || zone == 0 || zone == 14);
	if (fitted) {
		vec3 an = abs(v_nrm);
		int kind = an.y > 0.75 ? (v_nrm.y > 0.0 ? 1 : 2) : 0;
		if (zone != 2 && kind == 0 || zone == 2 && kind != 0) {
			vec2 q = an.x > an.y && an.x > an.z ? p.zy : (an.y > an.z ? p.xz : p.xy);
			vec3 t1 = an.x > an.y && an.x > an.z ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
			vec3 t2 = kind == 0 ? vec3(0.0, 1.0, 0.0) : vec3(0.0, 0.0, 1.0);
			float px = max(length(dFdx(q)), length(dFdy(q)));
			float near = 1.0 - smoothstep(0.012, 0.05, px);
			float tone, dark, t_, d_;
			float h = room_h(q, kind, tone, dark);
			if (near > 0.01) {
				float st = max(0.004, px);
				vec2 g = vec2(room_h(q + vec2(st, 0.0), kind, t_, d_), room_h(q + vec2(0.0, st), kind, t_, d_)) - h;
				vec3 slope = (t1 * g.x + t2 * g.y) / st * near;
				NORMAL = normalize(NORMAL - (VIEW_MATRIX * vec4(MODEL_NORMAL_MATRIX * slope, 0.0)).xyz);
			}
			if (kind == 1) {          // (the deck: satin plates, their edges and lugs rubbed bright)
				col = mix(iron * 1.5, steel * 0.55, 0.3) * tone * (0.86 + 0.2 * fine);
				col = mix(col, steel * 0.9, smoothstep(0.0045, 0.0075, h) * 0.45 * near);
				rough = 0.36 + 0.22 * hash2(floor(q / 1.2) + 3.3) + 0.1 * fine;
				met = 0.6;
			} else if (kind == 2) {
				col = iron * 1.7 * tone;
				rough = 0.55;
				met = 0.35;
			} else {
				col *= mix(1.0, tone, 0.45);
				rough = 0.42 + 0.12 * fine;
			}
			col *= 1.0 - 0.8 * dark * mix(0.35, 1.0, near);
		}
	}
	if (painted) {
		// (seams, grime gathering low and in them, chips to bare metal, streaks; stone: blocks, veins)
		vec2 sm = seams(p, v_nrm);
		float s = sm.x;
		col *= mix(mix(0.45, 0.3, blocks), 1.0, fitted ? 1.0 : s);
		col *= 1.0 + (sm.y - 0.5) * 0.3 * blocks;
		if (plated > 0.0 && zone != 6 && zone != 12) {
			vec2 pl = plating(p, v_nrm);
			col *= mix(1.0, pl.x * mix(0.5, 1.0, pl.y), plated);
			rough += (pl.x - 0.98) * 0.6 * plated;
		}
		if (courses > 0.0 && zone != 6 && zone != 12) {
			col *= coursed(p, v_nrm, courses) * (0.86 + 0.28 * n3(p * 0.004));
		}
		if (marble > 0.0) {
			float vein = n3(p * 0.11 + vec3(n3(p * 0.3) * 0.5));
			col *= 1.0 - marble * 0.3 * (1.0 - smoothstep(0.0, 0.035, abs(vein - 0.5)));
			rough = mix(rough, 0.22, marble * 0.6);
		}
		float grime = smoothstep(0.35, 0.8, big * 0.6 + mid * 0.4) * 0.35 * wear;
		col *= 1.0 - grime;
		float streak = smoothstep(0.55, 0.75, n3(p * vec3(1.6, 0.08, 1.6))) * 0.25 * wear;
		col *= 1.0 - streak;
		float chip_n = n3(p * 0.4 + vec3(4.7)) * 0.7 + n3(p * 1.1) * 0.3;
		float chip = smoothstep(0.72, 0.75, chip_n + (1.0 - s) * 0.06) * wear * (1.0 - marble) * (1.0 - blocks) * (1.0 - inside);   // (none in a kept room)
		col = mix(col, steel * 0.7 * (0.75 + 0.4 * grain), chip);
		met = mix(met, 0.35, chip);
		rough = mix(rough, 0.4, chip);
	}
	if (zone == 6 || zone == 7 || zone == 12) {
		emit += col * flood;
	}
	if (!FRONT_FACING) {
		// (the hull's inside: bare dark metal)
		col = iron * 0.6;
		met = 0.3;
		rough = 0.7;
		emit = vec3(0.0);
	}
	if (sunk > 0.0) {   // (years on the sea floor: bleached, silt lying on what faces up, weed in patches, pale crust in clumps)
		vec3 q = v_obj;
		float a = n3(q * 0.12 + vec3(1.7)) * 0.6 + n3(q * 0.5) * 0.4;
		float f = n3(q * 2.6 + vec3(3.1));
		float upw = clamp((mat3(INV_VIEW_MATRIX) * NORMAL).y, 0.0, 1.0);
		col = mix(col, vec3(dot(col, vec3(0.3, 0.55, 0.15))), 0.45 * sunk) * mix(1.0, 0.62, sunk);
		float weed = smoothstep(0.44, 0.6, a + (f - 0.5) * 0.3) * sunk;
		col = mix(col, mix(vec3(0.05, 0.075, 0.03), vec3(0.13, 0.15, 0.06), f), weed * 0.85);
		float silt = smoothstep(0.35, 0.85, upw + (f - 0.5) * 0.5) * sunk;
		col = mix(col, vec3(0.3, 0.27, 0.2) * (0.8 + 0.4 * f), silt * 0.75);
		float crust = smoothstep(0.62, 0.7, n3(q * 1.3 + vec3(8.3)) * 0.75 + n3(q * 3.2) * 0.25) * sunk;
		col = mix(col, vec3(0.46, 0.42, 0.35) * (0.7 + 0.6 * n3(q * 9.0)), crust * 0.8);
		rough = mix(rough, 0.95, sunk);
		met *= 1.0 - sunk;
		emit *= 1.0 - sunk;
	}
	ALBEDO = col;
	ROUGHNESS = rough;
	METALLIC = met * (1.0 - inside * 0.7);
	SPECULAR = 0.5;
	EMISSION = emit;
}
