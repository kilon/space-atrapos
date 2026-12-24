// ECurve materials (scripts/world/ecurve/ec_materials.gd; design §5): a face's material is a row of the table
// texture `ec_table` - the row its vertices' CUSTOM0.x - 64 RGBA32F texels: 8 of base, then 8 layers x 7.
//   base: 0 albedo (r, g, b, slot) | 1 (metal, rough, emit, alpha) | 2 emission colour (r, g, b, slot) |
//         3 (layer count, family, flags, layout version)
//   layer i at 8 + 7 i: 0 (kind, on, blend, opacity) | 1 channels (albedo, rough, metal, emit) | 2 colour A |
//         3 colour B | 4 params 0..3 | 5 (params 4..6, height channel) | 6 mask (kind, invert, p0, p1)
// A colour's slot: -1 the literal colour (sRGB), else the palette's (these uniforms: one material a palette).
// The layer kinds (ec_materials.KINDS / PARAMS - the param order is the texels'):
//   1 solid, 2 gradient, 3 noise (fbm / cellular / ridged / value), 4 rect, 5 circle, 6 stripes, 7 grid (seams,
//   panels), 8 hazard, 9 dots, 10 emblem (a roundel or a banner), 11 frieze, 12 ashlar (cut stone, cyclopean),
//   13 marble, 14 picture (the towns' frescoes), 15 wear (grime, chips, streaks), 16 plaster, 17 wood, 18 flame
//   (a lamp, a beacon, a fire), 19 screen (a radar).
// Each kind gives a colour, its coverage, a value (its height pattern), roughness / metal targets and a glow; the
// layer's blend (mix, multiply, add, screen, overlay, height = no colour) puts it over what's under it, times its
// opacity and its mask. Coordinates (a `coord` param): 0 UV (metres along the face), 1 UV2 (the face's 0..1),
// 2 the object's own plane (metres, by the face's main axis); a gradient also 3 height (object y), 4 x, 5 z.
// Noise is the world's 3D noise in object space, faded out with distance (a feature under a few pixels: its mean,
// not sampled at all). Ported looks: empire.gdshader (seams, emblems, banners, friezes, wear, lamps, screens, wood)
// and building.gdshader (ashlar, cyclopean blocks, plaster, pictures) - ec_devices / ec_pictures.

#ifndef GAME_TIME_DECL
#define GAME_TIME_DECL
global uniform float game_time;   // (the world's clock: stops while the game is paused - scripts/core/game_clock.gd)
#endif
#include "res://shaders/world/relief.gdshaderinc"

uniform sampler2D ec_table : filter_nearest, repeat_disable;
// (a town's lamps: 0 by day .. 1 by night - CosmosTown.set_lit; materials flagged "night" glow by it, "day_fold"
// folded away by day, "lamp" sunk into the bowl by day - building.gdshader's; 1 where nobody sets it)
instance uniform float lamp_lit = 1.0;
uniform sampler3D noise_tex : filter_linear, repeat_enable;
uniform vec3 p_main : source_color = vec3(0.80, 0.74, 0.62);
uniform vec3 p_accent : source_color = vec3(0.46, 0.08, 0.06);
uniform vec3 p_second : source_color = vec3(0.10, 0.36, 0.42);
uniform vec3 p_iron : source_color = vec3(0.20, 0.20, 0.21);
uniform vec3 p_steel : source_color = vec3(0.62, 0.61, 0.60);
uniform vec3 p_gold : source_color = vec3(0.83, 0.62, 0.22);
uniform vec3 p_lamp : source_color = vec3(1.0, 0.58, 0.2);
uniform vec3 p_screen : source_color = vec3(0.25, 0.65, 1.0);
uniform vec3 p_emblem_ground : source_color = vec3(0.46, 0.08, 0.06);
uniform vec3 p_emblem_ink : source_color = vec3(0.80, 0.74, 0.62);
uniform vec3 p_frieze_ground : source_color = vec3(0.80, 0.74, 0.62);
uniform vec3 p_frieze_ink : source_color = vec3(0.46, 0.08, 0.06);
uniform int emblem = 0;
uniform int frieze = 0;
uniform float wear = 1.0;
uniform float inside = 0.0;
uniform float blocks = 0.0;
uniform float marble = 0.0;
uniform float panel = 2.2;
uniform float flood = 0.0;
uniform float sway = 0.0;
uniform float glow = 1.0;
// (a town's palette - ec_materials.make_palette(town, "town"): its cut stone, Mycenae's great blocks, the fresco
// band's pattern and ink, the gilt)
uniform float t_ashlar = 1.0;
uniform float t_cyclopean = 0.0;
uniform int t_band = 0;
uniform vec3 t_band_ink : source_color = vec3(0.93, 0.88, 0.74);
uniform vec3 t_gilt : source_color = vec3(0.98, 0.7, 0.26);

#include "res://shaders/world/ecurve/ec_devices.gdshaderinc"
#include "res://shaders/world/ecurve/ec_pictures.gdshaderinc"

const int EC_BASE = 8;
const int EC_LAYER = 7;

vec4 ec_texel(int row, int t) {
	return texelFetch(ec_table, ivec2(t, row), 0);
}

vec3 ec_linear(vec3 c) {
	return mix(c / 12.92, pow(max(c + 0.055, vec3(0.0)) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

vec3 ec_palette(int i) {
	if (i == 0) return p_main;
	if (i == 1) return p_accent;
	if (i == 2) return p_second;
	if (i == 3) return p_iron;
	if (i == 4) return p_steel;
	if (i == 5) return p_gold;
	if (i == 6) return p_lamp;
	if (i == 7) return p_screen;
	if (i == 8) return p_emblem_ground;
	if (i == 9) return p_emblem_ink;
	if (i == 10) return p_frieze_ground;
	return p_frieze_ink;
}

// A colour texel: the palette's slot, or the literal colour made linear.
vec3 ec_colour(vec4 code) {
	return code.a > -0.5 ? ec_palette(int(code.a + 0.5)) : ec_linear(max(code.rgb, vec3(0.0)));
}

vec3 ec_blend(vec3 dst, vec3 src, int mode, float a) {
	if (mode == 1) return mix(dst, dst * src, a);                                   // multiply
	if (mode == 2) return dst + src * a;                                            // add
	if (mode == 3) return mix(dst, 1.0 - (1.0 - dst) * (1.0 - src), a);             // screen
	if (mode == 4) {                                                                // overlay
		vec3 o = mix(2.0 * dst * src, 1.0 - 2.0 * (1.0 - dst) * (1.0 - src), step(0.5, dst));
		return mix(dst, o, a);
	}
	if (mode == 5) return dst;                                                      // height: no colour
	return mix(dst, src, a);                                                        // mix
}

float ec_n3(vec3 p) {
	return texture(noise_tex, p).r;
}

// The object's own plane at p (metres): across and up a wall, x z on a top (building.gdshader's face_uv).
vec2 ec_plane(vec3 p, vec3 n) {
	vec3 a = abs(n);
	if (a.y > 0.7) return p.xz;
	return a.x > a.z ? vec2(p.z, p.y) : vec2(p.x, p.y);
}

// A layer's 2D coordinates: 0 UV (m), 1 UV2 (0..1), 2 the object's plane (m).
vec2 ec_coord(int c, vec2 uv, vec2 uv2, vec3 obj, vec3 nrm) {
	if (c == 1) return uv2;
	if (c == 2) return ec_plane(obj, nrm);
	return uv;
}

// Worley (cellular) noise: the distance to the nearest of the cells' random points (0 at one .. about 1).
float ec_cell(vec3 p) {
	vec3 i = floor(p);
	vec3 f = p - i;
	float d = 1.0;
	for (int z = -1; z <= 1; z++) {
		for (int y = -1; y <= 1; y++) {
			for (int x = -1; x <= 1; x++) {
				vec3 o = vec3(float(x), float(y), float(z));
				vec3 c = i + o;
				vec3 h = vec3(rl_hash3(c), rl_hash3(c + vec3(311.0, 0.0, 0.0)), rl_hash3(c + vec3(0.0, 173.0, 0.0)));
				d = min(d, length(o + h - f));
			}
		}
	}
	return clamp(d, 0.0, 1.0);
}

// Noise `type` at p (object m) `scale` cycles a metre, `oct` octaves; `px` metres a pixel: octaves finer than a few
// pixels not sampled (their mean, 0.5) - the distance fade.
float ec_noise(int type, vec3 p, float scale, int oct, float px) {
	float s = max(scale, 1e-4);
	float vis = 1.0 - smoothstep(0.06, 0.14, s * px);   // (a cycle under ~8 pixels: faded)
	if (vis <= 0.0) {
		return 0.5;
	}
	float v;
	if (type == 1) {
		v = ec_cell(p * s);
	} else if (type == 3) {
		v = rl_noise3(p * s).x;
	} else {
		float sum = 0.0;
		float tot = 0.0;
		float amp = 1.0;
		float f = s;
		int n = clamp(oct, 1, 6);
		for (int k = 0; k < 6; k++) {
			if (k >= n) break;
			float w = 1.0 - smoothstep(0.06, 0.14, f * px);
			if (w <= 0.0) break;
			float x = ec_n3(p * f + vec3(float(k) * 7.31));
			if (type == 2) x = 1.0 - abs(2.0 * x - 1.0);   // (ridged)
			sum += mix(0.5, x, w) * amp;
			tot += amp;
			amp *= 0.5;
			f *= 2.03;
		}
		v = sum / max(tot, 1e-4);
	}
	return mix(0.5, v, vis);
}

// Seams on a grid: x 0 on a seam .. 1, y the block's own number. `sp` m between them (0: the palette's `panel` -
// empire.gdshader's seams: courses 1.6 x as tall, every other one half a block along on masonry (`blocks`)).
vec2 ec_seams(vec2 q, float sp, float width, float px) {
	bool pal = sp <= 0.0;
	float pnl = pal ? panel : sp;
	float asp = pal ? 1.6 : 1.0;
	float bl = pal ? blocks : 0.0;
	q /= pnl;
	q.y *= asp;
	q.x += 0.5 * step(0.5, fract(floor(q.y) * 0.5)) * bl;
	vec2 f = abs(fract(q + 0.5) - 0.5) * pnl;
	float d = min(f.x, f.y / asp);
	float far = smoothstep(0.01, 0.05, px);   // (too small to see: no seam - nor its shimmer)
	float w = (width > 0.0 ? width / 0.023 : 1.0) * mix(1.0, 2.2, bl);
	return vec2(mix(smoothstep(0.012 * w, 0.035 * w, d), 1.0, far), rl_hash2(floor(q + 0.5) + 0.5));
}

// --- cut stone (building.gdshader's masonry, its height and its look) -------------------------------------------

vec4 ec_courses(vec2 uv, vec2 size, float jit, float salt) {
	float row = floor(uv.y / size.y);
	float x = uv.x / size.x + rl_hash3(vec3(row, salt, 1.0) + 0.5) + (rl_hash3(vec3(row, salt, 2.0) + 0.5) - 0.5) * 0.3;
	float c = floor(x);
	float b0 = c + (rl_hash3(vec3(c, row, salt) + 0.5) - 0.5) * jit;
	float b1 = c + 1.0 + (rl_hash3(vec3(c + 1.0, row, salt) + 0.5) - 0.5) * jit;
	float lo;
	float hi;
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

// Courses of blocks: height (m); info x the joint (0..1), y the block's number, z where it's chipped.
float ec_masonry(vec2 uv, vec2 size, float jit, float joint_w, float fine, out vec3 info) {
	vec4 b = ec_courses(uv, size, jit, 3.0);
	vec3 n1 = rl_noise2(uv * 2.3 + 3.0);
	float corner = smoothstep(0.75, 0.98, max(abs(b.z - 0.5), abs(b.w - 0.5)) * 2.0);
	float chip = smoothstep(0.5, 0.85, n1.x * 0.6 + rl_noise2(uv * 9.0 + 5.1).x * 0.4 + corner * 0.25) * 0.03;
	float g = b.x - chip * 0.4;
	float joint = 1.0 - smoothstep(joint_w * 0.33, joint_w, b.x);
	float arris = smoothstep(0.0, 0.016 + chip, g - 0.003);
	vec2 t = vec2(rl_hash3(vec3(b.y * 97.0, 1.0, 3.0)), rl_hash3(vec3(b.y * 97.0, 2.0, 3.0))) - 0.5;
	float tilt = dot(t, (b.zw - 0.5) * size) * 0.014;
	float dressed = (n1.x - 0.5) * 0.009 + (rl_noise2(uv * 23.0 + 3.0).x - 0.5) * 0.002 * fine;
	info = vec3(joint, b.y, (1.0 - arris) * step(0.004, chip) * (1.0 - joint));
	return mix(-0.01, 0.012 + tilt + dressed, arris);
}

vec2 ec_polygons(vec2 uv) {
	vec2 g = floor(uv);
	vec2 f = fract(uv);
	float d1 = 9.0;
	float d2 = 9.0;
	float id = 0.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 o = vec2(float(i), float(j));
			vec2 h = vec2(rl_hash2(g + o + 0.5), rl_hash2(g + o + vec2(41.5, 7.5)));
			float d = length(o + 0.15 + 0.7 * h - f);
			if (d < d1) { d2 = d1; d1 = d; id = h.x; } else if (d < d2) { d2 = d; }
		}
	}
	return vec2(d2 - d1, id);
}

// Many-sided blocks (Mycenae's): like ec_masonry - each bulging, rough-hewn, its joints deep.
float ec_cyclopean(vec2 uv, float fine, out vec3 info) {
	vec2 pg = ec_polygons(uv / 1.15);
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

// Plaster: trowelled unevenly; where it's fallen away (spalls, more near the ground) the mud bricks behind.
// x height (m), y spalled (0..1); info: the bricks' (joint, clay tone, grit).
vec2 ec_plaster(vec2 uv, float up, float amount, out vec3 info) {
	vec3 a = rl_noise2(uv * vec2(0.9, 1.3) + 3.0);
	vec3 b = rl_noise2(uv * 2.6 + 7.0);
	float spall = smoothstep(0.715, 0.74, a.x * 0.75 + b.x * 0.25 + (1.0 - smoothstep(0.0, 1.8, up)) * 0.08 + (amount - 1.0) * 0.1);
	float trowel = (b.x - 0.5) * 0.004;
	info = vec3(0.0);
	if (spall <= 0.0) {
		return vec2(trowel, 0.0);
	}
	vec4 k = ec_courses(uv, vec2(0.36, 0.11), 0.25, 41.0);
	float n = rl_noise2(uv * 14.0).x;
	float g = k.x - n * 0.012;
	float joint = 1.0 - smoothstep(0.004, 0.012, g);
	info = vec3(joint, k.y, n);
	float bh = mix(-0.008, 0.004 * k.y, smoothstep(0.0, 0.015, g));
	return vec2(mix(trowel, -0.014 + bh, spall), spall);
}

// --- masks -----------------------------------------------------------------------------------------------------

// A layer's mask (its last texel: kind, invert, p0, p1): 1 when none. Kinds as masks: 1 solid = faces turned up
// (normal y over p0, p1 soft), 2 gradient = height (0 at object y p0 .. 1 at p1), 3 noise (scale p0, over p1),
// 4 rect (UV2: half-size p0 x p1 round the middle), 5 circle (UV2: radius p0, soft p1), 6 stripes (UV m: width p0,
// gap p1), 7 grid (UV m: every p0, lines p1 wide), 8 hazard (UV m: width p0), 9 dots (UV m: every p0, radius p1),
// 15 wear (grime's patches; scale p0).
float ec_mask(vec4 m, vec3 obj, vec3 nrm, vec2 uv, vec2 uv2, float px) {
	int k = int(m.x + 0.5);
	if (k <= 0) {
		return 1.0;
	}
	float v = 1.0;
	float aa = max(px, 1e-4);
	if (k == 1) {
		float soft = max(m.w, 0.02);
		v = smoothstep(m.z - soft, m.z + soft, nrm.y);
	} else if (k == 2) {
		v = clamp((obj.y - m.z) / (abs(m.w - m.z) > 1e-4 ? m.w - m.z : 1e-4), 0.0, 1.0);
	} else if (k == 3) {
		v = smoothstep(m.w - 0.06, m.w + 0.06, ec_noise(0, obj, max(m.z, 0.01), 3, px));
	} else if (k == 4) {
		vec2 d = abs(uv2 - 0.5) - vec2(m.z, m.w);
		v = 1.0 - step(0.0, max(d.x, d.y));
	} else if (k == 5) {
		float d = length(uv2 - 0.5) - m.z;
		v = 1.0 - smoothstep(-max(m.w, 0.002), max(m.w, 0.002), d);
	} else if (k == 6) {
		float per = max(m.z + m.w, 1e-3);
		float t = fract(uv.x / per) * per;
		v = step(t, m.z);
	} else if (k == 7) {
		vec2 f = abs(fract(uv / max(m.z, 1e-3) + 0.5) - 0.5) * max(m.z, 1e-3);
		v = 1.0 - smoothstep(m.w * 0.5, m.w * 0.5 + aa, min(f.x, f.y));
	} else if (k == 8) {
		v = step(0.5, fract((uv.x + uv.y) / max(2.0 * m.z, 1e-3)));
	} else if (k == 9) {
		vec2 c = (fract(uv / max(m.z, 1e-3)) - 0.5) * max(m.z, 1e-3);
		v = 1.0 - smoothstep(m.w - aa, m.w + aa, length(c));
	} else if (k == 15) {
		float sc = m.z > 0.0 ? m.z : 1.0;
		float big = ec_noise(3, obj, 0.045 * 8.0 * sc, 1, px);
		float mid = ec_noise(0, obj, 0.21 * sc, 1, px);
		v = smoothstep(0.35, 0.8, big * 0.6 + mid * 0.4);
	}
	return m.y > 0.5 ? 1.0 - v : v;
}

// --- the surface -----------------------------------------------------------------------------------------------

// The surface of material `row`: albedo, roughness, metallic, emission (linear, already its strength), alpha, and a
// height (m) the body bends its normal by.
struct EcSurface {
	vec3 albedo;
	float rough;
	float metal;
	vec3 emission;
	float alpha;
	float height;
};

// The material's flags (base texel 3's b): sway 1, wind 2, clean 4, night 8, day_fold 16, lamp 32.
int ec_flags(int row) {
	return int(ec_texel(row, 3).z + 0.5);
}

// `obj` / `nrm` object space; `uv` metres, `uv2` the face's 0..1, `aux` the face's colour (fa); `px` metres a pixel
// (on the object), `px2` UV2 a pixel.
EcSurface ec_surface(int row, vec3 obj, vec3 nrm, vec2 uv, vec2 uv2, vec4 aux, float px, float px2) {
	vec4 b0 = ec_texel(row, 0);
	vec4 b1 = ec_texel(row, 1);
	vec4 b2 = ec_texel(row, 2);
	vec4 b3 = ec_texel(row, 3);
	EcSurface s;
	s.albedo = ec_colour(b0);
	s.metal = b1.x;
	s.rough = b1.y;
	float emit = b1.z;
	s.alpha = b1.w;
	s.height = 0.0;
	vec3 emit_col = ec_colour(b2);
	vec3 e_add = vec3(0.0);
	int flags = int(b3.z + 0.5);
	bool clean = (flags & 4) != 0;
	float seam = 1.0;   // (the last grid's seams: wear's chips gather along them)
	float fine = 1.0 / (1.0 + px * px * 600.0);   // (fine detail fading with distance: no shimmer)
	int count = min(int(b3.x + 0.5), 8);
	for (int i = 0; i < count; i++) {
		int t = EC_BASE + i * EC_LAYER;
		vec4 h = ec_texel(row, t);
		if (h.y < 0.5) {
			continue;
		}
		int kind = int(h.x + 0.5);
		int blend = int(h.z + 0.5);
		vec4 ch = ec_texel(row, t + 1);
		vec4 pa = ec_texel(row, t + 4);
		vec4 pb = ec_texel(row, t + 5);
		float a = h.w * ec_mask(ec_texel(row, t + 6), obj, nrm, uv, uv2, px);
		if (a <= 0.0) {
			continue;
		}
		vec3 ca = ec_colour(ec_texel(row, t + 2));
		if (kind == 1) {   // solid
			s.albedo = mix(s.albedo, ec_blend(s.albedo, ca, blend, 1.0), a * ch.x);
			s.rough = mix(s.rough, pa.x, a * ch.y);
			s.metal = mix(s.metal, pa.y, a * ch.z);
			emit = mix(emit, pa.z, a * ch.w);
			if (ch.w > 0.5 && pa.z > 0.0 && b2.a < -0.5 && b2.r == 1.0 && b2.g == 1.0 && b2.b == 1.0) {
				emit_col = ca;   // (a glowing solid with no emission colour of its own: its own colour)
			}
			s.height += pb.w * a * 0.004;
			continue;
		}
		if (kind == 15) {   // wear: grime gathering low and in the seams, streaks down, chips to bare metal
			if (clean || wear <= 0.0) {
				continue;
			}
			float sc = pa.w > 0.0 ? pa.w : 1.0;
			float big = ec_noise(0, obj, 0.045 * sc, 1, px);
			float mid = ec_noise(0, obj, 0.21 * sc, 1, px);
			float grain = ec_noise(0, obj, 5.0 * sc, 1, px);
			float grime = smoothstep(0.35, 0.8, big * 0.6 + mid * 0.4) * 0.35 * wear * pa.x;
			float streak = 0.0;
			float vis = 1.0 - smoothstep(0.06, 0.14, 1.6 * sc * px);
			if (vis > 0.0) {
				streak = smoothstep(0.55, 0.75, ec_n3(obj * vec3(1.6, 0.08, 1.6) * sc)) * 0.25 * wear * pa.z * vis;
			}
			float chip_n = ec_noise(0, obj + vec3(4.7 / 0.4), 0.4 * sc, 1, px) * 0.7 + ec_noise(0, obj, 1.1 * sc, 1, px) * 0.3;
			float chip = smoothstep(0.72, 0.75, chip_n + (1.0 - seam) * 0.06) * wear * pa.y * (1.0 - marble) * (1.0 - blocks);
			if (ch.x > 0.5) {
				vec3 dirt = mix(vec3(1.0), ca * 2.0, 0.5);   // (grime's tint: its colour A, about grey = none)
				s.albedo *= mix(vec3(1.0), (1.0 - grime) * (1.0 - streak) * dirt, a);
				vec3 bare = ec_colour(ec_texel(row, t + 3)) * 0.7 * (0.75 + 0.4 * grain);
				s.albedo = mix(s.albedo, bare, chip * a);
			}
			if (ch.z > 0.5) s.metal = mix(s.metal, 0.35, chip * a);
			if (ch.y > 0.5) s.rough = mix(s.rough, 0.4, chip * a);
			s.height -= pb.w * chip * a * 0.002;
			continue;
		}
		vec3 cb = ec_colour(ec_texel(row, t + 3));
		vec3 col = ca;
		float cov = 1.0;     // (how much of the face the layer covers here)
		float rcov = -1.0;   // (its roughness / metal's cover: -1 the same)
		float val = 1.0;     // (its height pattern: 0..1 times `hk` m - or metres times hk 1)
		float hk = 0.004;    // (the height channel's depth for `val`, m)
		float rt = -1.0;     // (roughness / metal targets: -1 none)
		float mt = -1.0;
		vec3 em = vec3(0.0);
		float aa = max(px, 1e-4);
		if (kind == 2) {   // gradient: mode, coord, angle, start | end, rough, metal
			int c = int(pa.y + 0.5);
			float x;
			if (c >= 3) {
				x = c == 3 ? obj.y : (c == 4 ? obj.x : obj.z);
			} else {
				vec2 q = ec_coord(c, uv, uv2, obj, nrm);
				if (pa.x > 0.5) {
					x = length(q - (c == 1 ? vec2(0.5) : vec2(0.0)));
				} else {
					float an = radians(pa.z);
					x = dot(q, vec2(cos(an), sin(an)));
				}
			}
			float span = abs(pb.x - pa.w) > 1e-5 ? pb.x - pa.w : 1e-5;
			val = clamp((x - pa.w) / span, 0.0, 1.0);
			col = mix(ca, cb, val);
			rt = pb.y;
			mt = pb.z;
		} else if (kind == 3) {   // noise: type, scale, octaves, lo | hi, rough, metal
			float n = ec_noise(int(pa.x + 0.5), obj, pa.y, int(pa.z + 0.5), px);
			val = pb.x > pa.w ? smoothstep(pa.w, pb.x, n) : n;
			col = mix(ca, cb, val);
			rcov = val;
			rt = pb.y;
			mt = pb.z;
		} else if (kind == 4) {   // rect: x, y, w, h | soft, coord, rough
			vec2 q = ec_coord(int(pb.y + 0.5), uv, uv2, obj, nrm);
			float e = int(pb.y + 0.5) == 1 ? max(px2, 1e-4) : aa;
			vec2 d = abs(q - pa.xy) - pa.zw * 0.5;
			float dd = max(d.x, d.y);
			cov = 1.0 - smoothstep(-pb.x - e, pb.x + e, dd);
			val = cov;
			rt = pb.z;
		} else if (kind == 5) {   // circle: x, y, r, soft | coord, rough, metal
			vec2 q = ec_coord(int(pb.x + 0.5), uv, uv2, obj, nrm);
			float e = int(pb.x + 0.5) == 1 ? max(px2, 1e-4) : aa;
			float d = length(q - pa.xy) - pa.z;
			cov = 1.0 - smoothstep(-pa.w - e, pa.w + e, d);
			val = cov;
			rt = pb.y;
			mt = pb.z;
		} else if (kind == 6) {   // stripes: width, gap, angle, soft | coord, rough, metal
			int sc = int(pb.x + 0.5);
			float e = sc == 1 ? max(px2, 1e-4) : aa;
			float per = max(pa.x + pa.y, 1e-4);
			float x;
			float wide = pa.x;
			if (sc >= 3) {
				// coord 3 / 4 / 5: bands across the object's y / x / z (m), leaning `angle` degrees with height - an
				// animal's stripes: a low noise bends each one, another swells and pinches it (never ruled lines)
				x = (sc == 3 ? obj.y : (sc == 4 ? obj.x : obj.z)) + (sc == 3 ? obj.z : obj.y) * tan(radians(pa.z));
				x += (ec_noise(0, obj, 0.4 / per, 2, px) - 0.5) * per * 0.8;
				wide *= 0.5 + ec_noise(0, obj + vec3(7.3, 1.9, 4.1), 0.8 / per, 2, px);
			} else {
				vec2 q = ec_coord(sc, uv, uv2, obj, nrm);
				float an = radians(pa.z);
				x = dot(q, vec2(cos(an), sin(an)));
			}
			float m = fract(x / per) * per;
			float sw = pa.w + e;
			// (a stripe from 0 to `wide` of each period; the next one's soft leading edge reaching back over this period's end -
			// it read `m - per`, which is under -sw nearly everywhere: the whole face was covered, no stripes at all)
			cov = smoothstep(-sw, sw, m) * (1.0 - smoothstep(wide - sw, wide + sw, m)) + (1.0 - smoothstep(-sw, sw, per - m));
			cov = clamp(cov, 0.0, 1.0) * (1.0 - smoothstep(0.3, 0.6, e / per));   // (finer than a pixel: gone)
			val = cov;
			rt = pb.y;
			mt = pb.z;
		} else if (kind == 7) {   // grid (seams, panels): spacing, width, depth, coord | rough, metal, tone
			vec2 q = ec_coord(int(pa.w + 0.5), uv, uv2, obj, nrm);
			vec2 sm = ec_seams(q, pa.x, pa.y, px);
			seam = sm.x;
			cov = 1.0 - sm.x;
			float tone = pb.z * (pa.x <= 0.0 ? blocks : 1.0);
			if (ch.x > 0.5 && tone > 0.0) {
				s.albedo *= 1.0 + (sm.y - 0.5) * 0.3 * tone * a;   // (each block its own tone)
			}
			if (pa.x <= 0.0) {
				col = ca * mix(1.0, 0.67, blocks);   // (masonry's joints deeper)
			}
			val = sm.x - 1.0;   // (sunk at the seams)
			hk = pa.z > 0.0 ? pa.z : 0.004;
			rt = pb.x;
			mt = pb.y;
		} else if (kind == 8) {   // hazard: width, angle, coord, rough | metal
			vec2 q = ec_coord(int(pa.z + 0.5), uv, uv2, obj, nrm);
			float an = radians(pa.y);
			float x = dot(q, vec2(cos(an), sin(an)));
			float w = max(pa.x, 1e-4);
			val = step(0.5, fract(x / (2.0 * w)));
			col = mix(cb, ca, val);
			rt = pa.w;
			mt = pb.x;
		} else if (kind == 9) {   // dots: spacing, r, coord, soft | rough, metal
			int c = int(pa.z + 0.5);
			vec2 q = ec_coord(c, uv, uv2, obj, nrm);
			float e = c == 1 ? max(px2, 1e-4) : aa;
			float sp = max(pa.x, 1e-4);
			vec2 cell = (fract(q / sp) - 0.5) * sp;
			cov = 1.0 - smoothstep(pa.y - pa.w - e, pa.y + pa.w + e, length(cell));
			val = cov;
			rt = pb.x;
			mt = pb.y;
		} else if (kind == 10) {   // emblem: index, size, style, coord | rough, rim
			int idx = pa.x < -0.5 ? emblem : int(pa.x + 0.5);
			vec2 q = ec_coord(int(pa.w + 0.5), uv, uv2, obj, nrm);
			float ink;
			if (pa.z > 0.5) {   // (a banner: the emblem on cloth - the bull's head for the Minoans)
				ink = ecd_banner(q, idx);
				col = mix(cb * 0.9, mix(ca, p_gold, 0.35), ink);
			} else {            // (a roundel: the device in its disc, a rim round it)
				float size = pa.y > 0.0 ? pa.y : 0.82;
				vec2 d = vec2(q.x * 2.0 - 1.0, 1.0 - q.y * 2.0);
				float r0 = length(d);
				ink = ecd_device(d / size, idx) * step(r0, size * 0.976);
				if (pb.y > 0.5) {
					ink = max(ink, smoothstep(size * 1.024, size * 1.049, r0) * (1.0 - smoothstep(size * 1.134, size * 1.159, r0)));
				}
				col = mix(cb, ca, ink);
			}
			val = ink;
			rt = pb.x;
			em = col * flood;
		} else if (kind == 11) {   // frieze: index, repeats, coord, rough
			// (index -1 the palette's `frieze`; -2 a town's fresco band - t_band: spirals, meander, lambdas, rosettes,
			// egg and dart - in its ink)
			bool band = pa.x < -1.5;
			int idx = band ? (t_band == 0 ? 4 : (t_band == 4 ? 3 : t_band)) : (pa.x < -0.5 ? frieze : int(pa.x + 0.5));
			bool plain = aux.r + aux.g + aux.b + aux.a > 3.99;   // (no aux colour of its own: white)
			float reps = pa.y > 0.0 ? pa.y : (plain ? 1.6 : max(1.0, round(aux.g * 40.0)));
			float x = (int(pa.z + 0.5) == 1 || (pa.y <= 0.0 && !plain)) ? uv2.x * reps : uv.x * reps;
			float ink = ecd_frieze_at(fract(x), 1.0 - uv2.y, idx);
			col = mix(cb, band ? t_band_ink : ca, ink);
			val = ink;
			rt = pa.w;
			em = col * flood;
		} else if (kind == 12) {   // ashlar: w, h, joint, tone | style, depth, rough
			int st = int(pb.x + 0.5);
			bool cyc = st == 1 || (st >= 2 && t_cyclopean > 0.5);
			bool on = st < 2 || cyc || (st == 2 ? t_ashlar > 0.5 : t_ashlar > 1.5);
			if (!on) {
				continue;
			}
			vec2 q = ec_plane(obj, nrm);
			vec3 inf;
			float hgt = cyc ? ec_cyclopean(q, fine, inf) : ec_masonry(q, vec2(pa.x > 0.0 ? pa.x : 0.95, pa.y > 0.0 ? pa.y : 0.42), 0.4, pa.z > 0.0 ? pa.z : 0.009, fine, inf);
			float own = inf.y;
			float tone = pa.w > 0.0 ? pa.w : 1.0;
			vec3 hue = mix(vec3(1.04, 1.0, 0.93), vec3(0.95, 0.98, 1.04), fract(own * 5.3));
			vec3 stone = s.albedo * mix(vec3(1.0), (0.84 + 0.3 * own) * hue * (0.9 + 0.18 * rl_noise2(q * 4.0 + own * 9.0).x), tone);
			stone = mix(stone, stone * 1.15 + 0.012, inf.z * 0.5);
			if (cyc) {
				stone *= 1.0 - 0.65 * inf.x;   // (the great blocks' joints deep and dark)
			}
			col = mix(stone, ca * (0.8 + 0.3 * rl_noise2(q * 3.0).x), inf.x * (0.4 + 0.6 * fine));
			val = hgt;
			hk = pb.y > 0.0 ? pb.y : 1.0;
			rt = mix(pb.z + (own - 0.5) * 0.12, 1.0, inf.x);
		} else if (kind == 13) {   // marble: scale, contrast, rough, palette
			float amt = pa.y * (pa.w > 0.5 ? marble : 1.0);
			if (amt <= 0.0) {
				continue;
			}
			float sc = pa.x > 0.0 ? pa.x : 1.0;
			float vein = ec_noise(0, obj + vec3(ec_noise(0, obj, 0.3 * sc, 1, px) * 0.5 / (0.11 * sc)), 0.11 * sc, 1, px);
			float vm = 1.0 - smoothstep(0.0, 0.035, abs(vein - 0.5));
			col = mix(s.albedo, s.albedo * ca, amt * 0.6);
			cov = vm;
			rcov = amt * 0.6;
			val = 1.0 - vm;
			rt = pa.z;
		} else if (kind == 14) {   // picture: index, coord
			vec2 q = ec_coord(int(pa.y + 0.5), uv, uv2, obj, nrm);
			float e = int(pa.y + 0.5) == 1 ? max(px2, 1e-4) : aa;
			int pid = pa.x < -0.5 ? int((1.0 - aux.a) * 64.0 + 0.5) : int(pa.x + 0.5);   // (-1: the face's aux alpha)
			vec4 pic = ecp_picture(pid, q, e * 0.75);
			col = mix(pic.rgb, vec3(dot(pic.rgb, vec3(0.3, 0.5, 0.2))), 0.16);
			rt = mix(0.8, 0.34, pic.a);
			mt = pic.a * 0.6;
			val = pic.a;
		} else if (kind == 16) {   // plaster: scale, spall, depth, rough | style
			bool on = pb.x < 0.5 || (t_ashlar < 1.5 && t_cyclopean < 0.5);   // (style 1: a town's - its walls not cut stone)
			if (!on) {
				continue;
			}
			float sc = pa.x > 0.0 ? pa.x : 1.0;
			vec2 q = ec_plane(obj, nrm) * sc;
			vec3 inf;
			vec2 ph = ec_plaster(q, max(obj.y, 0.0), pa.y > 0.0 ? pa.y : 1.0, inf);
			vec3 clay = mix(inf.y < 0.16 ? vec3(0.085, 0.045, 0.04) : vec3(0.29, 0.1, 0.055), vec3(0.45, 0.21, 0.105), inf.y * inf.y) * (0.75 + 0.4 * inf.z);   // (fired clay: a few burnt dark)
			clay = mix(clay, vec3(0.36, 0.32, 0.25) * (0.8 + 0.3 * inf.z), inf.x * 0.9);   // (lime mortar)
			col = mix(s.albedo, clay, ph.y);
			col *= 1.0 - 0.35 * smoothstep(0.3, 0.7, ph.y) * (1.0 - smoothstep(0.7, 1.0, ph.y));
			rcov = ph.y;
			val = ph.x;
			hk = pa.z > 0.0 ? pa.z : 1.0;
			rt = pa.w > 0.0 ? pa.w : 0.95;
		} else if (kind == 17) {   // wood: scale, rings, rough
			float sc = pa.x > 0.0 ? pa.x : 1.0;
			vec3 p = obj * sc;
			float w = ec_noise(0, p * vec3(1.0, 7.5, 7.5), 0.08, 1, px * sc);
			float rn = fract((p.z + p.y * 0.6) * (pa.y > 0.0 ? pa.y : 9.0) + w * 2.2);
			float fib = ec_noise(0, p * vec3(1.0, 35.0, 35.0), 0.4, 1, px * sc);
			col = mix(cb, ca, smoothstep(0.3, 0.7, rn) * 0.6 + fib * 0.4) * (0.92 + 0.16 * ec_noise(0, obj, 0.21, 1, px));
			val = rn;
			rt = pa.z > 0.0 ? pa.z : 0.4;
		} else if (kind == 18) {   // flame: flicker, speed, beacon, tone | strength
			vec3 lamp = ca;
			bool plain = aux.r + aux.g + aux.b + aux.a > 3.99;   // (no aux colour of its own: white - the palette's lamp)
			if (pa.w > 0.5 && !plain) {   // (the face's colour picks the light: port red, starboard green, white, an engine's blue)
				float tone = aux.b;
				if (tone > 0.875) lamp = vec3(0.35, 0.7, 1.0);
				else if (tone > 0.625) lamp = vec3(1.0, 0.97, 0.9);
				else if (tone > 0.375) lamp = vec3(0.1, 1.0, 0.3);
				else if (tone > 0.125) lamp = vec3(1.0, 0.08, 0.05);
			}
			float lit = 1.0;
			if (pa.z > 0.5 && aux.g > 0.004 && aux.g < 0.999) {   // (a beacon: flashing, its place in the beat the face's green)
				float beat = fract(game_time * 0.65 + aux.g * 3.7);
				lit = 0.06 + 2.2 * (smoothstep(0.0, 0.02, beat) * (1.0 - smoothstep(0.07, 0.12, beat)));
			}
			if (pa.x > 0.0) {
				float fl = ec_n3(obj * 2.0 + vec3(0.0, -game_time * 1.3 * (pa.y > 0.0 ? pa.y : 1.0), 0.0));
				lit *= mix(1.0, 0.45 + 1.1 * fl, pa.x);
			}
			col = lamp;
			em = lamp * (pb.x > 0.0 ? pb.x : 3.2) * lit;
			rt = 0.3;
		} else if (kind == 19 && pa.w > 0.5) {   // screen, style 1: a lit display - header, bars, a map with a sweep, text lines
			vec2 u = uv2;
			float tt = game_time;
			float gl = smoothstep(0.05, 0.0, min(abs(fract(u.x * 24.0) - 0.5), abs(fract(u.y * 12.0) - 0.5)) - 0.46);
			float head = step(0.9, u.y) * (0.55 + 0.3 * step(0.5, fract(u.x * 7.0)));
			float bid = floor((u.x - 0.05) / 0.04);
			float bh = 0.12 + 0.55 * abs(sin(bid * 1.7 + tt * (0.3 + 0.4 * fract(bid * 0.37))));
			float inb = step(0.05, u.x) * step(u.x, 0.45) * step(0.08, u.y);
			float bars = inb * step(u.y, 0.08 + bh) * step(fract((u.x - 0.05) / 0.04), 0.72);
			vec2 mq = (u - vec2(0.73, 0.46)) * vec2(1.9, 1.0) * 2.0;
			float mr = length(mq);
			float mp = step(mr, 0.95) * (smoothstep(0.05, 0.0, abs(fract(mr * 3.0) - 0.5) - 0.45) * 0.6
				+ pow(max(0.0, cos(atan(mq.y, mq.x) - tt * 1.1)), 20.0) * 0.9
				+ step(0.9, fract(sin(dot(floor(mq * 7.0), vec2(12.9, 78.2))) * 4375.0)) * 0.6);
			float ln = floor(u.y * 14.0);
			float lw = fract(sin(ln * 91.7) * 4375.0) * 0.28 + 0.06;
			float lines = step(0.52, u.x) * step(u.x, 0.52 + lw) * step(fract(u.y * 14.0), 0.4) * step(u.y, 0.78) * step(0.05, u.y) * step(u.y, 0.2 + 0.0)
				+ step(0.03, u.x) * step(u.x, 0.03 + lw * 0.8) * step(fract(u.y * 14.0), 0.4) * step(0.8, u.y) * step(u.y, 0.88);
			float flick = 0.94 + 0.06 * sin(tt * 37.0 + u.y * 6.0);
			col = vec3(0.01, 0.03, 0.05);
			em = ca * (0.22 + 0.25 * gl + head + bars * 0.9 + mp + lines * 0.8) * flick;
			rt = 0.1;
			mt = 0.0;
		} else if (kind == 19) {   // screen (a radar): rings, grid, sweep
			vec2 q = uv2 * 2.0 - 1.0;
			float rr = length(q);
			float rings = smoothstep(0.04, 0.0, abs(fract(rr * (pa.x > 0.0 ? pa.x : 4.0)) - 0.5) - 0.44);
			float grid = smoothstep(0.03, 0.0, min(abs(fract(uv2.x * 8.0) - 0.5), abs(fract(uv2.y * 5.0) - 0.5)) - 0.46) * pa.y;
			float sw = pow(max(0.0, cos(atan(q.y, q.x) - game_time * 1.3)), 24.0) * step(rr, 1.0) * pa.z;
			col = vec3(0.02, 0.04, 0.06);
			em = ca * (0.25 + 0.9 * max(rings * step(rr, 1.0), grid * 0.5) + sw);
			rt = 0.08;
			mt = 0.0;
		}
		float ac = a * cov;
		if (ch.x > 0.5 && blend != 5) {
			s.albedo = mix(s.albedo, ec_blend(s.albedo, col, blend, 1.0), ac);
		}
		float ar = a * (rcov >= 0.0 ? rcov : cov);
		if (ch.y > 0.5 && rt >= 0.0) s.rough = mix(s.rough, rt, ar);
		if (ch.z > 0.5 && mt >= 0.0) s.metal = mix(s.metal, mt, ar);
		if (ch.w > 0.5) e_add += em * ac;
		if (pb.w > 0.5 || blend == 5) {
			s.height += val * hk * a;
		}
	}
	s.emission = (emit_col * emit + e_add) * glow;
	if ((flags & 8) != 0) {
		s.emission *= lamp_lit;
	}
	return s;
}

// The normal `nv` (view space) bent by a height `h` (m) at `pv` (view space): the relief a layer's height channel
// makes, no triangles (building.gdshader's relief()). Called where control flow is uniform (derivatives).
vec3 ec_bump(vec3 nv, vec3 pv, float h) {
	vec3 dpx = dFdx(pv);
	vec3 dpy = dFdy(pv);
	vec3 r1 = cross(dpy, nv);
	vec3 r2 = cross(nv, dpx);
	float det = dot(dpx, r1);
	vec3 g = (dFdx(h) * r1 + dFdy(h) * r2) * sign(det);
	vec3 n = abs(det) * nv - g;
	return dot(n, n) > 1e-20 ? normalize(n) : nv;
}
