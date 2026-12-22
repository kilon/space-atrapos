// Rocks: the asteroids in the 3D game (CosmosRocks) and the planets' boulders (CosmosPlanet - their custom data all
// 0.5: no tumbling). Each instance tumbling about its own axis (INSTANCE_CUSTOM: axis xyz, speed w) by `clock` - set
// from the script, which so knows where each rock's veins are now. What it's made of: granite, limestone, sandstone,
// basalt, schist or (in space) a pitted space rock - a world has two or three of them (by its tone), each rock one,
// its beds tilted its own way - from tools/make_rock_textures.py's pictures (RG normal, B height, A tone), laid on once
// over the whole rock and once in metres, a grain close up; the colours each stone's own, held to the world's tone. On a planet's boulders only (not in
// space): lichen crusts in patches, and moss in the hollows and cracks where the world is temperate - masks of their
// own, never a tint over the whole rock.
shader_type spatial;

#include "res://shaders/world/relief.gdshaderinc"

#include "res://shaders/world/rock_tex.gdshaderinc"

uniform sampler3D noise_tex : filter_linear, repeat_enable;
uniform vec4 tone : source_color = vec4(0.42, 0.38, 0.34, 1.0);
uniform float clock = 0.0;
uniform float rough = 0.95;     // (ice: smoother - RingIceLook)
uniform float frost = 0.0;      // 0: stone .. 1: ice (its grain fainter, bluer in the hollows)
uniform float moss = -1.0;      // a planet's boulders: how much moss in their hollows (< 0: judged from the world's tone)

uniform float crust = 0.0;      // under the sea: how much of it is grown over - pink, ochre and purple crusts, weed
uniform vec3 fill = vec3(0.0);  // (under the sea: the water's own light, all round)

varying vec3 v_obj;
varying vec3 v_on;             // (its mesh's own normal)
varying flat float v_own;       // (this rock's own: its shade, its stone)
varying flat float v_scale;     // (m a unit of its mesh)
varying flat float v_planet;    // (1: a planet's boulder - lichen and moss)
varying flat int v_kind;        // (what it's made of)
varying flat vec2 v_tilt;       // (its beds' tilt: sines about x and z)
varying mat3 v_tov;             // (a gradient on its mesh to the view: its normal map's turn)

vec3 rot(vec3 v, vec3 k, float a) {
	return v * cos(a) + cross(k, v) * sin(a) + k * dot(k, v) * (1.0 - cos(a));
}

void vertex() {
	v_obj = VERTEX;
	v_on = NORMAL;
	vec3 k = normalize(INSTANCE_CUSTOM.xyz * 2.0 - 1.0 + vec3(0.001));
	float a = clock * (INSTANCE_CUSTOM.w - 0.5) * 0.6;
	VERTEX = rot(VERTEX, k, a);
	NORMAL = rot(NORMAL, k, a);
	v_planet = abs(INSTANCE_CUSTOM.w - 0.5) < 0.002 && abs(INSTANCE_CUSTOM.x - 0.5) < 0.002 ? 1.0 : 0.0;
	// (its own shade from what's its own - its spin's axis and rate, a boulder's scale (a space rock's shrinks as it's mined: it stays the same stone) - not from where it is: the world moves
	// with the origin and turns with its planet, and every shade jumped as it did)
	v_own = fract(sin(dot(INSTANCE_CUSTOM, vec4(12.9898, 78.233, 37.719, 21.317)) + v_planet * floor(length(MODEL_MATRIX[0].xyz) * 64.0 + 0.5) * 0.1114) * 43758.5453);   // (the scale rounded: the turning matrix's float noise in it flickered the shade)
	mat3 mv = mat3(MODELVIEW_MATRIX);
	v_scale = pow(max(abs(determinant(mv)), 1e-9), 1.0 / 3.0);
	// What it's made of: a world's own two or three stones - pale worlds limestone and sandstone, dark ones basalt.
	float lum = sqrt(dot(tone.rgb, vec3(0.3, 0.55, 0.15)));
	float wh = fract(sin(dot(tone.rgb, vec3(41.3, 289.1, 97.7))) * 4375.85);   // (the world's own)
	float pick = fract(v_own * 9.7);
	ivec3 of = lum > 0.56 ? (wh < 0.5 ? ivec3(SANDSTONE, LIMESTONE, GRANITE) : ivec3(LIMESTONE, SANDSTONE, SCHIST))
		: lum < 0.34 ? ivec3(BASALT, SCHIST, GRANITE)
		: (wh < 0.35 ? ivec3(GRANITE, LIMESTONE, SCHIST) : ivec3(LIMESTONE, GRANITE, SANDSTONE));
	if (crust > 0.0) of = ivec3(LIMESTONE, BASALT, GRANITE);
	else if (v_planet < 0.5) of = ivec3(SPACE, SPACE, GRANITE);
	v_kind = frost > 0.5 ? GRANITE : (pick < 0.5 ? of.x : (pick < 0.8 ? of.y : of.z));
	v_tilt = (vec2(fract(v_own * 17.3), fract(v_own * 23.9)) - 0.5) * 0.7;
	mat3 r = mat3(rot(vec3(1.0, 0.0, 0.0), k, a), rot(vec3(0.0, 1.0, 0.0), k, a), rot(vec3(0.0, 0.0, 1.0), k, a));
	v_tov = transpose(inverse(mv)) * r * v_scale;
}

void fragment() {
	vec3 p = v_obj;
	float s = v_scale;
	float px = length(fwidth(p)) * s;                       // (m a pixel)
	float near = 1.0 - smoothstep(0.004, 0.03, px);         // (the millimetres' grain: only close)
	float mid = 1.0 - smoothstep(0.03, 0.25, px);
	// Laid on by the face it's on, not only the mesh's smooth normal: where the two part (a dent, a ridge) the picture smeared.
	vec3 on = normalize(v_on);
	vec3 dx = dFdx(p), dy = dFdy(p);
	vec3 fn = cross(dx, dy);
	fn = dot(fn, fn) > 1e-20 ? normalize(fn) * (dot(fn, on) < 0.0 ? -1.0 : 1.0) : on;
	vec2 c = sqrt(1.0 - v_tilt * v_tilt);
	mat3 T = mat3(vec3(1.0, 0.0, 0.0), vec3(0.0, c.x, v_tilt.x), vec3(0.0, -v_tilt.x, c.x)) * mat3(vec3(c.y, v_tilt.y, 0.0), vec3(-v_tilt.y, c.y, 0.0), vec3(0.0, 0.0, 1.0));
	vec3 q = T * p, qx = T * dx, qy = T * dy;               // (in its beds' own frame)
	vec3 w = pow(abs(T * normalize(fn * 0.6 + on * 0.4)), vec3(6.0));
	w /= w.x + w.y + w.z + 1e-5;
	int kind = v_kind;
	int top = kind == SANDSTONE ? LIMESTONE : (kind == SCHIST ? GRANITE : kind);
	float h1;
	float h2;
	float h3 = 0.5;
	vec4 T1 = rk_solid(q + v_own * 7.0, qx, qy, w, kind, top, 1.15, h1);   // (over the whole rock)
	vec4 T2 = rk_solid(q * s, qx * s, qy * s, w, kind, top, s > 6.0 ? 2.2 : 0.8, h2);   // (in metres: there however close you stand)
	float use2 = smoothstep(0.5, 1.3, s) * mid;                 // (a small stone: its one size is both)
	float close = 1.0 - smoothstep(0.0012, 0.006, px);
	vec4 T3 = close > 0.0 ? rk_solid(q * s, qx * s, qy * s, w, GRAIN, GRAIN, 1.0, h3) : vec4(0.0, 0.0, 0.0, 0.5);
	vec3 g = T1.xyz * mix(0.85, 0.7, use2) + T2.xyz * 0.7 * use2 + T3.xyz * 0.5 * close;
	g = g * T * (kind == SCHIST ? 0.75 : 1.15);   // (back to the mesh's frame: T's inverse, its transpose)
	vec4 L = rl_noise3(p * 1.7 + v_own * 13.0);
	float m1 = texture(noise_tex, p * 0.9).r * 0.6 + texture(noise_tex, p * 3.3).r * 0.4;
	float cr = min((1.0 - smoothstep(0.05, 0.30, h1)) + (1.0 - smoothstep(0.05, 0.28, h2)) * 0.6 * use2, 1.0);   // (the cracks and hollows)
	float tn = mix(T1.w, 0.5, use2 * 0.35) * 2.0 * mix(1.0, T2.w * 2.0, use2 * 0.75) * mix(1.0, T3.w * 2.0, close * 0.6);
	// Its colours: the stone's own two (its pale and its dark parts), as light as the world's tone, this rock's own shade.
	float k = fract(v_own * 3.7);
	vec3 base = stone_tone(tone.rgb, mix(0.15, 0.8, k));
	vec3 pale;
	vec3 dark;
	if (kind == GRANITE) { pale = mix(vec3(1.36, 1.32, 1.26), vec3(1.40, 1.22, 1.10), k); dark = vec3(0.80, 0.82, 0.86); }
	else if (kind == LIMESTONE) { pale = vec3(1.62, 1.54, 1.38); dark = vec3(1.02, 0.96, 0.84); }
	else if (kind == SANDSTONE) { pale = mix(vec3(1.62, 1.28, 0.88), vec3(1.50, 1.05, 0.72), k); dark = mix(vec3(1.05, 0.72, 0.45), vec3(0.95, 0.50, 0.32), k); }
	else if (kind == BASALT) { pale = vec3(0.86, 0.84, 0.84); dark = vec3(0.52, 0.52, 0.56); }
	else if (kind == SCHIST) { pale = vec3(1.08, 1.12, 1.12); dark = vec3(0.58, 0.63, 0.66); }
	else { pale = vec3(1.02, 0.95, 0.88); dark = vec3(0.58, 0.53, 0.50); }
	vec3 stone = base * 1.25 * mix(dark, pale, smoothstep(0.35, 1.15, tn + (m1 - 0.5) * 0.7)) * mix(0.72, 1.18, clamp(tn * 0.5, 0.0, 1.0)) * (0.88 + 0.3 * fract(v_own * 7.1));
	// Weather: rust come out of it in stains, a dark skin in blotches (desert varnish, wet), the cracks full of dirt.
	float rust = smoothstep(0.58, 0.82, L.x + (T1.w - 0.5) * 0.6 + (m1 - 0.5) * 0.4) * (kind == LIMESTONE ? 0.35 : (kind == SPACE ? 0.25 : (kind == GRANITE ? 0.32 : 0.45)));
	stone = mix(stone, stone * vec3(1.25, 0.86, 0.55), rust);
	float skin = smoothstep(0.62, 0.30, L.x + (m1 - 0.5) * 0.5);
	stone *= 1.0 - 0.26 * skin;
	stone *= 1.0 - 0.34 * cr;
	float hollow = smoothstep(0.55, 0.3, L.x);              // (0..1: the low, sheltered parts)
	float ro = rough - (kind == SCHIST ? 0.22 : (kind == BASALT ? 0.12 : (kind == GRANITE ? 0.08 : 0.0))) * (1.0 - cr);
	vec4 F = near > 0.0 ? rl_noise3(p * s * 24.0) : vec4(0.5, 0.0, 0.0, 0.0);
	vec3 ice = tone.rgb * (0.82 + 0.3 * m1) * mix(vec3(0.78, 0.88, 1.0), vec3(1.0), smoothstep(0.3, 0.7, m1));
	ice *= mix(1.0, tn, 0.45);
	ice = mix(ice, ice * vec3(0.45, 0.68, 0.92), cr * 0.7);      // (its cracks deep blue)
	vec3 col = mix(stone, ice, frost);
	// A planet's boulders: earth about their feet, lichen in rosettes, moss in the hollows and cracks (a temperate
	// world's: not on pale deserts, dark lava, cold blue stone) - masks of their own, each with its own relief.
	if (v_planet > 0.5 && frost < 0.5) {
		float lum = sqrt(dot(tone.rgb, vec3(0.3, 0.55, 0.15)));   // (its lightness as it looks: sRGB-ish)
		float temperate = smoothstep(0.17, 0.24, lum) * (1.0 - smoothstep(0.62, 0.72, lum)) * (1.0 - smoothstep(0.0, 0.06, tone.b - tone.r));
		float mk = moss >= 0.0 ? moss : 0.5 * temperate;    // (sparing: the rock reads as stone, not green)
		vec3 pm = p * s;                                     // (in metres: the same size on every boulder)
		float foot = smoothstep(0.05, -0.5, p.y + (m1 - 0.5) * 0.5);
		col = mix(col, col * vec3(0.72, 0.62, 0.50), foot * 0.7);
		// (lichen: the picture from the side it faces most, in colonies, on the open faces; grey-green, some of it orange)
		vec3 an = abs(on);
		int ax = an.x > an.y && an.x > an.z ? 0 : (an.y > an.z ? 1 : 2);
		vec2 lu = ax == 0 ? pm.zy : (ax == 1 ? pm.xz : pm.xy);
		vec2 lx = (ax == 0 ? dx.zy : (ax == 1 ? dx.xz : dx.xy)) * s;
		vec2 ly = (ax == 0 ? dy.zy : (ax == 1 ? dy.xz : dy.xy)) * s;
		vec4 LC = rk_flat(lu + v_own * 3.0, lx, ly, LICHEN, 1.0);
		float colony = smoothstep(0.60, 0.76, rl_noise3(pm * 1.6 + 31.0).x + (on.y - 0.2) * 0.10);
		float lich = smoothstep(0.75 - 0.55 * colony, 0.95 - 0.55 * colony, LC.z) * smoothstep(0.0, 0.2, colony) * (1.0 - cr) * (0.35 + 0.65 * temperate) * (1.0 - foot);
		float mx = max(an.x, max(an.y, an.z));
		lich *= smoothstep(0.03, 0.16, mx - (an.x + an.y + an.z - mx - min(an.x, min(an.y, an.z))));   // (none where two sides meet: no seam)
		float kindl = rl_noise3(pm * 1.9 + 3.0).x;
		vec3 lcol = mix(vec3(0.34, 0.35, 0.28), vec3(0.36, 0.21, 0.055), smoothstep(0.66, 0.74, kindl)) * (kindl < 0.3 ? 0.35 : 1.0);
		col = mix(col, lcol * (LC.w * 2.0) * (0.5 + 0.9 * lum), lich * 0.62);
		ro = mix(ro, 1.0, lich);
		g = mix(g, g * 0.4 + (ax == 0 ? vec3(0.0, LC.y, LC.x) : (ax == 1 ? vec3(LC.x, 0.0, LC.y) : vec3(LC.xy, 0.0))) * 0.6 * mid, lich);
		vec4 MN = rl_noise3(pm * 1.4 + 7.0);
		float mm = smoothstep(0.62, 0.80, hollow * 0.40 + cr * 0.28 + MN.x * 0.45 + on.y * 0.12) * mk;
		vec4 MF = near > 0.0 ? rl_noise3(pm * 60.0) : vec4(0.5, 0.0, 0.0, 0.0);   // (its tufts)
		vec3 mcol = mix(vec3(0.035, 0.045, 0.014), vec3(0.10, 0.12, 0.035), MN.x) * (0.6 + 0.8 * MF.x);
		col = mix(col, mcol, mm);
		ro = mix(ro, 1.0, mm);
		g = mix(g, g * 0.3 + 0.0015 * 60.0 * MF.yzw * near, mm);   // (soft: its own fuzz, not the stone's grain)
	}
	if (crust > 0.0) {
		vec3 pm = p * s;
		float c1 = rl_noise3(pm * 1.3 + v_own * 9.0).x;
		float c2 = rl_noise3(pm * 2.1 + 19.0).x;
		float ck = smoothstep(0.42, 0.55, c1 + (F.x - 0.5) * 0.2) * crust;
		vec3 cc = mix(mix(vec3(0.42, 0.13, 0.2), vec3(0.34, 0.2, 0.05), smoothstep(0.45, 0.52, c2)), vec3(0.1, 0.17, 0.05), smoothstep(0.6, 0.67, c2));
		col = mix(col * 1.25, cc * (0.7 + 0.7 * F.x) * (0.6 + 0.4 * tn), ck * 0.85);
		ro = mix(ro, 0.8, ck);
	}
	EMISSION = col * fill;
	ALBEDO = col;
	ROUGHNESS = clamp(ro + (1.0 - m1) * 0.25 * frost, 0.0, 1.0);
	SPECULAR = 0.4;
	NORMAL = rl_bend(NORMAL, v_tov * g * (1.0 - 0.35 * frost));
}
