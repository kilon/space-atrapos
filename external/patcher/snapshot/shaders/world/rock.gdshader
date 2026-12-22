// Rocks: the asteroids in the 3D game (CosmosRocks) and the planets' boulders (CosmosPlanet - their custom data all
// 0.5: no tumbling). Each instance tumbling about its own axis (INSTANCE_CUSTOM: axis xyz, speed w) by `clock` - set
// from the script, which so knows where each rock's veins are now. The stone made here, all procedural: its tone
// kept to natural stone (greys, browns, ochres - stone_tone: a green world's tone loses its green), each rock its own
// shade, mottled, grained with specks, its veins and cracks; its relief a normal map from its height (lumps, cracks,
// a grain in millimetres close up - the height's gradient bends the normal). On a planet's boulders only (not in
// space): lichen crusts in patches, and moss in the hollows and cracks where the world is temperate - masks of their
// own, never a tint over the whole rock.
shader_type spatial;

#include "res://shaders/world/relief.gdshaderinc"
#include "res://shaders/world/surface.gdshaderinc"

uniform sampler3D noise_tex : filter_linear, repeat_enable;
uniform vec4 tone : source_color = vec4(0.42, 0.38, 0.34, 1.0);
uniform float clock = 0.0;
uniform float rough = 0.95;     // (ice: smoother - RingIceLook)
uniform float frost = 0.0;      // 0: stone .. 1: ice (its grain fainter, bluer in the hollows)
uniform float moss = -1.0;      // a planet's boulders: how much moss in their hollows (< 0: judged from the world's tone)

varying vec3 v_obj;
varying vec3 v_on;             // (its mesh's own normal)
varying flat float v_own;       // (this rock's own: its shade, its stone)
varying flat float v_scale;     // (m a unit of its mesh)
varying flat float v_planet;    // (1: a planet's boulder - lichen and moss)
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
	// (its own shade from what's its own - its spin's axis and rate, its scale - not from where it is: the world moves
	// with the origin and turns with its planet, and every shade jumped as it did)
	v_own = fract(sin(dot(INSTANCE_CUSTOM, vec4(12.9898, 78.233, 37.719, 21.317)) + floor(length(MODEL_MATRIX[0].xyz) * 64.0 + 0.5) * 0.1114) * 43758.5453);   // (the scale rounded: the turning matrix's float noise in it flickered the shade)
	mat3 mv = mat3(MODELVIEW_MATRIX);
	v_scale = pow(max(abs(determinant(mv)), 1e-9), 1.0 / 3.0);
	v_planet = abs(INSTANCE_CUSTOM.w - 0.5) < 0.002 && abs(INSTANCE_CUSTOM.x - 0.5) < 0.002 ? 1.0 : 0.0;
	mat3 r = mat3(rot(vec3(1.0, 0.0, 0.0), k, a), rot(vec3(0.0, 1.0, 0.0), k, a), rot(vec3(0.0, 0.0, 1.0), k, a));
	v_tov = transpose(inverse(mv)) * r * v_scale;
}

void fragment() {
	vec3 p = v_obj;
	float s = v_scale;
	float px = length(fwidth(p)) * s;                       // (m a pixel)
	float near = 1.0 - smoothstep(0.004, 0.03, px);         // (the millimetres' grain: only close)
	float mid = 1.0 - smoothstep(0.03, 0.25, px);
	// Its stone: broken faces, cracks, a grain (stone) or beds laid one on another (strata - a third of the rocks), baked
	// with their normals: once the rock's own size over all of it, and once in metres - there however close you stand.
	vec3 on = normalize(v_on);
	vec3 dx = dFdx(p), dy = dFdy(p);
	int kind = fract(v_own * 5.3) < 0.2 && frost < 0.5 ? 9 : 8;
	vec4 L = rl_fbm3(p * 1.7 + v_own * 13.0, 2, 0.5, 1.0);
	float h1;
	float h2;
	vec4 T1 = sf_solid(p + v_own * 7.0, dx, dy, on, kind, 0.75, h1);
	vec4 T2 = sf_solid(p * s, dx * s, dy * s, on, 8, s > 6.0 ? 2.6 : 1.0, h2);
	float use2 = smoothstep(0.35, 0.9, s) * mid;                // (a small stone: its one size is both)
	vec3 g = 0.05 * 1.7 * L.yzw + T1.xyz * 0.65 + T2.xyz * 0.75 * use2;
	vec4 CM = rl_noise3(p * 0.8 + 17.0);
	float cr = (1.0 - smoothstep(0.03, 0.16, h1)) + (1.0 - smoothstep(0.03, 0.14, h2)) * 0.6 * use2;
	cr = min(cr, 1.0);
	// The world's tone held to natural stone, this rock's own shade, mottled, a second mineral in blotches, pale veins.
	float k = fract(v_own * 3.7);
	vec3 base = stone_tone(tone.rgb, mix(0.25, 0.9, k)) * (1.0 + 0.35 * fract(v_own * 7.1));
	float m1 = texture(noise_tex, p * 0.9).r * 0.6 + texture(noise_tex, p * 3.3).r * 0.4;
	vec3 stone = base * (0.95 + 0.55 * m1) * mix(1.0, T1.w * 2.0, kind == 9 ? 0.7 : 0.9) * mix(1.0, T2.w * 2.0, use2 * 0.7);
	float blot = smoothstep(0.35, 0.85, L.x + (m1 - 0.5) * 0.5);
	stone = mix(stone, stone * mix(vec3(1.0), stone_tone(tone.rgb, 1.0 - k) / max(base, vec3(0.02)), 0.8), blot * 0.35);
	vec4 F = near > 0.0 ? rl_noise3(p * s * 24.0) : vec4(0.5, 0.0, 0.0, 0.0);
	float vein = (1.0 - smoothstep(0.004, 0.012, abs(rl_noise3(p * 1.3 + 2.2).x - 0.5))) * smoothstep(0.6, 0.7, CM.x) * mid;   // (a pale vein, now and then)
	stone = mix(stone, mix(stone, vec3(0.78, 0.76, 0.72) * dot(base, vec3(0.33)) * 2.0, 0.7), vein * 0.55);
	float hollow = smoothstep(0.55, 0.3, L.x);              // (0..1: the low, sheltered parts)
	stone *= (1.0 - 0.2 * cr) * (1.0 - 0.22 * hollow);
	float ro = rough - 0.08 * vein;
	vec3 ice = tone.rgb * (0.82 + 0.3 * m1) * mix(vec3(0.78, 0.88, 1.0), vec3(1.0), smoothstep(0.3, 0.7, m1));
	vec3 col = mix(stone, ice, frost);
	// A planet's boulders: lichen in crusty patches, moss in the hollows and cracks (a temperate world's: not
	// on pale deserts, dark lava, cold blue stone) - both masks of their own, each with its own relief.
	if (v_planet > 0.5 && frost < 0.5) {
		float lum = sqrt(dot(tone.rgb, vec3(0.3, 0.55, 0.15)));   // (its lightness as it looks: sRGB-ish)
		float temperate = smoothstep(0.17, 0.24, lum) * (1.0 - smoothstep(0.42, 0.52, lum)) * (1.0 - smoothstep(0.0, 0.06, tone.b - tone.r));
		float mk = moss >= 0.0 ? moss : 0.35 * temperate;   // (sparing: the rock reads as stone, not green)
		vec3 pm = p * s;                                     // (in metres: the same size on every boulder)
		// (lichen: small crusty rosettes, a few centimetres, in clusters)
		float cluster = smoothstep(0.5, 0.65, rl_noise3(pm * 1.1 + 31.0).x);
		float LN = rl_noise3(pm * 11.0 + 3.0).x;
		float lich = smoothstep(0.62, 0.68, LN + (F.x - 0.5) * 0.3) * cluster * (0.35 + 0.65 * temperate);
		vec3 lcol = mix(vec3(0.32, 0.31, 0.27), vec3(0.42, 0.27, 0.08), smoothstep(0.45, 0.6, rl_noise3(pm * 0.7 + 3.0).x));
		col = mix(col, mix(lcol, col, 0.4) * (0.8 + 0.4 * F.x), lich * 0.45);
		ro = mix(ro, 1.0, lich);
		vec4 MN = rl_noise3(pm * 1.4 + 7.0);
		float mm = smoothstep(0.7, 0.86, hollow * 0.62 + cr * 0.12 + MN.x * 0.45) * mk;
		vec4 MF = rl_noise3(pm * 60.0);                       // (its tufts)
		vec3 mcol = mix(vec3(0.035, 0.038, 0.018), vec3(0.085, 0.09, 0.045), MN.x) * (0.7 + 0.6 * MF.x * near);
		col = mix(col, mcol, mm);
		ro = mix(ro, 1.0, mm);
		g = mix(g, g * 0.3 + 0.0015 * 60.0 * MF.yzw * near, mm);   // (soft: its own fuzz, not the stone's grain)
	}
	ALBEDO = col;
	ROUGHNESS = clamp(ro + (1.0 - m1) * 0.25 * frost, 0.0, 1.0);
	SPECULAR = 0.4;
	NORMAL = rl_bend(NORMAL, v_tov * g * (1.0 - 0.6 * frost));
}
