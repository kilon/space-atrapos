// Procedural relief for the materials made in their shaders (building, road, rock, flora): smooth value noise from
// integer hashes - no texture, no images - in 2D and 3D, each with its derivatives, so a surface's height can bend
// its normal (a normal map made here, from the height's gradient) without a second lookup. Also: the stones' tones
// (stone_tone - a rock's colour kept to greys, browns and ochres, never green).

uint rl_mix(uvec3 q) {
	q = q * uvec3(1597334677u, 3812015801u, 2798796415u);
	uint h = (q.x ^ q.y ^ q.z) * 1597334677u;
	h ^= h >> 16u;
	h *= 2246822519u;
	h ^= h >> 13u;
	return h;
}

// A number 0..1 for the lattice point at floor(p).
float rl_hash3(vec3 p) {
	return float(rl_mix(uvec3(ivec3(floor(p)) + ivec3(65536)))) * (1.0 / 4294967295.0);
}

float rl_hash2(vec2 p) {
	return rl_hash3(vec3(p, 17.0));
}

// 2D value noise (quintic: its slope smooth too): x the value 0..1, yz its derivatives.
vec3 rl_noise2(vec2 x) {
	vec2 i = floor(x);
	vec2 f = x - i;
	vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	vec2 du = 30.0 * f * f * (f * (f - 2.0) + 1.0);
	float a = rl_hash2(i);
	float b = rl_hash2(i + vec2(1.0, 0.0));
	float c = rl_hash2(i + vec2(0.0, 1.0));
	float d = rl_hash2(i + vec2(1.0, 1.0));
	float k1 = b - a, k2 = c - a, k4 = a - b - c + d;
	return vec3(a + k1 * u.x + k2 * u.y + k4 * u.x * u.y, du * vec2(k1 + k4 * u.y, k2 + k4 * u.x));
}

// 3D value noise: x the value 0..1, yzw its gradient.
vec4 rl_noise3(vec3 x) {
	vec3 i = floor(x);
	vec3 f = x - i;
	vec3 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	vec3 du = 30.0 * f * f * (f * (f - 2.0) + 1.0);
	float a = rl_hash3(i);
	float b = rl_hash3(i + vec3(1.0, 0.0, 0.0));
	float c = rl_hash3(i + vec3(0.0, 1.0, 0.0));
	float d = rl_hash3(i + vec3(1.0, 1.0, 0.0));
	float e = rl_hash3(i + vec3(0.0, 0.0, 1.0));
	float f2 = rl_hash3(i + vec3(1.0, 0.0, 1.0));
	float g = rl_hash3(i + vec3(0.0, 1.0, 1.0));
	float h = rl_hash3(i + vec3(1.0, 1.0, 1.0));
	float k0 = a, k1 = b - a, k2 = c - a, k3 = e - a;
	float k4 = a - b - c + d, k5 = a - c - e + g, k6 = a - b - e + f2, k7 = -a + b + c - d + e - f2 - g + h;
	float v = k0 + k1 * u.x + k2 * u.y + k3 * u.z + k4 * u.x * u.y + k5 * u.y * u.z + k6 * u.z * u.x + k7 * u.x * u.y * u.z;
	vec3 gr = du * vec3(k1 + k4 * u.y + k6 * u.z + k7 * u.y * u.z,
		k2 + k5 * u.z + k4 * u.x + k7 * u.z * u.x,
		k3 + k6 * u.x + k5 * u.y + k7 * u.x * u.y);
	return vec4(v, gr);
}

// A few octaves of 3D noise (value and gradient, the value about 0..1): `oct` of them, each twice as fine and
// `gain` as strong; `fade` (0..1) how much of the last one is kept (faded out with distance: no shimmer).
vec4 rl_fbm3(vec3 p, int oct, float gain, float fade) {
	vec4 s = vec4(0.0);
	float a = 1.0;
	float f = 1.0;
	float tot = 0.0;
	for (int k = 0; k < oct; k++) {
		float w = k == oct - 1 ? fade : 1.0;
		vec4 n = rl_noise3(p * f + float(k) * 7.31);
		s += vec4(n.x, n.yzw * f) * a * w;
		tot += a * w;
		a *= gain;
		f *= 2.03;
	}
	return s / max(tot, 1e-4);
}

// A normal (any space) bent by a height's gradient `g` (the same space; m a metre): the gradient's part along the
// surface tips it.
vec3 rl_bend(vec3 n, vec3 g) {
	return normalize(n - (g - n * dot(g, n)));
}

// A stone's colour from a world's tone: its lightness and warmth kept, its hue held to natural stone - greys,
// browns, ochres (a green or blue tone loses its green: stone isn't green - moss and lichen on it are made
// apart, as masks). `k` (0..1) picks among the stones: grey, brown, ochre.
vec3 stone_tone(vec3 t, float k) {
	float lum = dot(t, vec3(0.3, 0.55, 0.15));
	float warm = clamp((t.r - t.b) / max(lum, 0.02), -0.4, 0.6);   // (how warm it is: red over blue)
	vec3 grey = vec3(1.0, 0.985, 0.955);
	vec3 brown = vec3(1.1, 0.98, 0.84);
	vec3 ochre = vec3(1.22, 1.0, 0.7);
	vec3 hue = k < 0.5 ? mix(grey, brown, k * 2.0) : mix(brown, ochre, k * 2.0 - 1.0);
	hue = mix(hue, mix(vec3(0.97, 0.985, 1.03), ochre, smoothstep(-0.2, 0.6, warm)), 0.35);   // (the world's warmth in it)
	return lum * hue;
}
