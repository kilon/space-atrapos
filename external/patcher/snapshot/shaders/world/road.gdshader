shader_type spatial;
render_mode cull_back, depth_draw_opaque;
// A road between a world's towns (CosmosRoads): a ribbon draped over the ground.
// UV.x across (-1..1 the road, past +-0.9 its ragged shoulders - cut out), UV.y
// along it in metres; COLOR.r how paved it is (the stretch out of a city: worn
// cobbles, fading into the earth). Packed earth with two wheel ruts, a grassy
// crown, pebbles; the planet's own soil tints it. Its relief - ruts, pebbles, setts domed, tipped and chipped,
// their joints sunk - a normal map made here from its height. Pulled towards the camera a
// little with distance - a depth bias: never lost under the coarser ground far
// off, never shimmering in it close by.

uniform vec3 soil : source_color = vec3(0.45, 0.36, 0.27);
uniform vec3 stone : source_color = vec3(0.6, 0.57, 0.52);
uniform vec3 verge : source_color = vec3(0.33, 0.36, 0.2);

#include "res://shaders/world/relief.gdshaderinc"

const float HALF = 2.2;   // m: half the road's width (CosmosRoads.WIDTH)

varying vec2 v_uv;
varying float v_paved;
varying float v_bridge;   // (COLOR.g: on a bridge's deck - paved to its parapets, no verge)

// (Along the road it repeats every PERIOD m, seamlessly: each noise's lattice
// wraps there - its frequencies whole numbers of cells in it - and an integer
// hash: no precision lost thousands of metres along.)
const float PERIOD = 256.0;

float hash(vec2 p, vec2 per) {
	p = mod(p, per);
	uvec2 q = uvec2(ivec2(p) + ivec2(4096));
	uint h = q.x * 1597334677u ^ q.y * 3812015801u;
	h = (h ^ (h >> 15u)) * 2246822519u;
	h ^= h >> 13u;
	return float(h) * (1.0 / 4294967295.0);
}

// Value noise at `k` cells a metre (k * PERIOD whole: it wraps along the road).
float vnoise(vec2 m, float k) {
	vec2 p = m * k;
	vec2 per = vec2(8192.0, PERIOD * k);
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i, per), hash(i + vec2(1.0, 0.0), per), f.x), mix(hash(i + vec2(0.0, 1.0), per), hash(i + vec2(1.0, 1.0), per), f.x), f.y);
}

// Cobbles (in metres): rows of irregular setts (2.5 rows a metre: whole in PERIOD), each row shifted its own
// way, each joint across it pushed along - every stone its own length. x the distance to the stone's edge (m), y its
// own number, zw where in it (0..1 across, along).
vec4 cobbles(vec2 m) {
	vec2 per = vec2(8192.0, PERIOD * 2.5);
	vec2 p = m * vec2(3.4, 2.5);
	float row = mod(floor(p.y), per.y);
	p.x += step(1.0, mod(row, 2.0)) * 0.5 + (hash(vec2(row, 3.0), per) - 0.5) * 0.3;
	float c = floor(p.x);
	float b0 = c + (hash(vec2(c, row + 11.0), per) - 0.5) * 0.45;
	float b1 = c + 1.0 + (hash(vec2(c + 1.0, row + 11.0), per) - 0.5) * 0.45;
	float lo = p.x < b0 ? c - 1.0 + (hash(vec2(c - 1.0, row + 11.0), per) - 0.5) * 0.45 : (p.x >= b1 ? b1 : b0);
	float hi = p.x < b0 ? b0 : (p.x >= b1 ? c + 2.0 + (hash(vec2(c + 2.0, row + 11.0), per) - 0.5) * 0.45 : b1);
	float fy = fract(p.y);
	float e = min(min(p.x - lo, hi - p.x) / 3.4, min(fy, 1.0 - fy) / 2.5);
	return vec4(e, hash(vec2(floor(lo * 16.0), row + 5.0), per), (p.x - lo) / (hi - lo), fy);
}

// The surface's height (m): the earth's ruts, lumps and pebbles; the setts domed, each tipped its own way, chipped
// at their edges, pitted - worn flat and smooth in the wheel tracks - their joints sunk, full of earth. `fine`
// (0..1): how much of the millimetres to keep.
float relief(vec2 m, float pv, float fine) {
	float a = abs(m.x) / HALF;
	float rut = exp(-pow((a - 0.42) * 7.0, 2.0));
	float peb = smoothstep(0.8, 0.9, vnoise(m, 11.0));
	float earth = -rut * 0.03 + (vnoise(m, 6.0) - 0.5) * 0.02 + (vnoise(m, 19.0) - 0.5) * 0.008 * fine + peb * 0.012;
	vec4 cb = cobbles(m);
	float chip = smoothstep(0.55, 0.85, vnoise(m, 9.0) * 0.7 + vnoise(m, 23.0) * 0.3) * 0.03;
	float g = cb.x - chip;
	vec2 q = cb.zw * 2.0 - 1.0;
	float dome = (1.0 - q.x * q.x) * (1.0 - q.y * q.y);
	vec2 tip = vec2(hash(vec2(cb.y * 7919.0, 1.0), vec2(8192.0)), hash(vec2(cb.y * 7919.0, 2.0), vec2(8192.0))) - 0.5;
	float worn = 1.0 - rut * 0.7;
	float face = 0.018 + (0.012 * dome + dot(tip, q) * 0.008) * worn + (vnoise(m, 37.0) - 0.5) * 0.003 * fine;
	float sett = mix(-0.012 + (vnoise(m, 29.0) - 0.5) * 0.004 * fine, face, smoothstep(0.0, 0.02, g));
	return mix(earth, sett, pv);
}
void vertex() {
	v_uv = UV;
	v_paved = COLOR.r;
	v_bridge = COLOR.g;
	vec3 vp = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float d = length(vp);
	vp *= max(d - min(0.05 + d * 0.01, d * 0.5), 0.05) / max(d, 0.001);
	POSITION = PROJECTION_MATRIX * vec4(vp, 1.0);
}

void fragment() {
	vec2 m = vec2(v_uv.x * HALF, mod(v_uv.y, PERIOD));   // (metres: across, along)
	float a = abs(v_uv.x);
	float pv = v_paved;
	// Its edge: ragged, eaten by the verge.
	float edge = 1.02 - a + (vnoise(m, 0.75) - 0.5) * 0.3 + (vnoise(m, 5.0) - 0.5) * 0.12;
	ALPHA = smoothstep(0.0, 0.04, mix(edge, 1.0, v_bridge));
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	float n1 = vnoise(m * vec2(3.4, 1.0), 0.375);
	float n2 = vnoise(m, 7.0);
	// Earth: packed, darker in the ruts, grass along the crown, pebbles.
	float rut = exp(-pow((a - 0.42) * 6.0, 2.0));
	float crown = exp(-pow(v_uv.x * 4.5, 2.0));
	vec3 dirt = soil * (0.85 + 0.3 * n1) * (0.92 + 0.16 * n2);
	vec3 earth = mix(dirt, dirt * 0.76, rut * 0.8);
	earth = mix(earth, mix(verge, soil, 0.45), crown * smoothstep(0.35, 0.75, n1) * 0.65);
	float pebble = smoothstep(0.8, 0.9, vnoise(m, 11.0)) * (0.5 + 0.5 * vnoise(m, 31.0));
	earth = mix(earth, stone * (0.7 + 0.25 * n2), pebble * 0.45);
	// Cobbles: stones each its own tone and a little its own hue (natural stone: stone_tone), mottled, specked,
	// pale where chipped, their joints full of earth and grit - worn smooth and polished in the wheel tracks.
	vec4 cb = cobbles(m);
	float chip = smoothstep(0.55, 0.85, vnoise(m, 9.0) * 0.7 + vnoise(m, 23.0) * 0.3) * 0.03;
	float inside = smoothstep(0.004, 0.02, cb.x - chip);
	vec3 sett = stone_tone(stone, fract(cb.y * 3.7)) * (0.7 + 0.42 * cb.y) * (0.86 + 0.22 * n2) * (0.9 + 0.2 * vnoise(m, 13.0));
	sett *= 1.0 + 0.18 * (smoothstep(0.75, 0.85, vnoise(m, 47.0)) - smoothstep(0.75, 0.85, vnoise(m + 3.1, 47.0)));
	sett = mix(sett, sett * 1.15 + 0.01, (1.0 - smoothstep(chip + 0.005, chip + 0.02, cb.x)) * step(0.002, chip) * inside);   // (fresh stone where it's chipped)
	sett *= 0.85 + 0.15 * smoothstep(0.0, 0.03, cb.x);   // (grime along its edges)
	vec3 cobbled = mix(dirt * 0.55 * (0.8 + 0.4 * vnoise(m, 31.0)), sett, inside);
	vec3 col = mix(earth, cobbled, pv);
	float rough = mix(0.93 - rut * 0.1, mix(0.97, 0.74 - rut * 0.22 + (n2 - 0.5) * 0.1, inside), pv);
	// Its verges: the ground's grass and dust closing in at the sides.
	col = mix(col, mix(verge, soil, 0.5), smoothstep(0.8, 1.0, a + (n2 - 0.5) * 0.15) * 0.7 * (1.0 - v_bridge));
	ALBEDO = col;
	ROUGHNESS = rough;
	// Its normal map: the height's slope (finite differences about a pixel apart: as fine as the screen shows).
	float px = max(fwidth(v_uv.y), fwidth(v_uv.x * HALF));
	float fine = 1.0 / (1.0 + px * px * 2500.0);
	float e = clamp(px * 0.8, 0.004, 0.06);
	float h0 = relief(m, pv, fine);
	float hx = relief(m + vec2(e, 0.0), pv, fine);
	float hy = relief(m + vec2(0.0, e), pv, fine);
	NORMAL_MAP = normalize(vec3((h0 - hx) / e, (h0 - hy) / e, 1.0)) * 0.5 + 0.5;
}
