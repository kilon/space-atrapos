// The deep sky's great things (sky.gdshader, its half-size pass - 2026-12-22): one to a system, tens of degrees wide -
// a supernova's remnant, a planetary nebula, a stars' nursery or a spiral galaxy (external/images/nebula_refs) - from
// the shared 3D noise: webs of filaments, shells, dust lanes. `uv`: across it, its half-width 1.

float nb(vec3 p) { return textureLod(noise_tex, p, 0.0).r; }

float nb_fbm(vec3 p) {
	return nb(p) * 0.5 + nb(p * 2.7 + 0.31) * 0.27 + nb(p * 7.1 + 0.57) * 0.15 + nb(p * 19.0 + 0.13) * 0.08;
}

// Threads: bright where the noise crosses its middle.
float nb_web(vec3 p, float sharp) {
	float a = 1.0 - abs(nb(p) * 2.0 - 1.0) * 1.6;
	float b = 1.0 - abs(nb(p * 2.6 + 0.4) * 2.0 - 1.0) * 1.6;
	float c = 1.0 - abs(nb(p * 6.7 + 0.8) * 2.0 - 1.0) * 1.6;
	return pow(clamp(a, 0.0, 1.0), sharp) * 0.5 + pow(clamp(b, 0.0, 1.0), sharp) * 0.32 + pow(clamp(c, 0.0, 1.0), sharp) * 0.18;
}

uniform sampler2D great_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable, hint_default_transparent;

// The sky's great thing at `uv` (its half-width 1) from its map (tools/make_nebula_maps.py), each sky's its own: mirrored,
// bent and tinted by the seed `sd` towards its owner's colours. rgb: its light; a: how much it hides of what's behind.
vec4 great_nebula(vec2 uv, int kind, float sd, vec3 ca, vec3 cb) {
	float h1 = fract(sd * 0.6180), h2 = fract(sd * 0.7548), h3 = fract(sd * 0.5698);
	vec3 at = vec3(uv * 0.35, h3);
	float bend = kind == 3 ? 0.03 : 0.16;                                        // (a galaxy keeps its disc)
	uv += (vec2(nb(at + 0.1), nb(at + 0.6)) - 0.5) * bend * (0.5 + h2);
	vec2 q = uv * vec2(h1 > 0.5 ? 0.5 : -0.5, h2 > 0.5 ? 0.6667 : -0.6667) + 0.5;
	if (q.x < 0.0 || q.x > 1.0 || q.y < 0.0 || q.y > 1.0) return vec4(0.0);
	vec2 cell = vec2(float(kind % 2), float(kind / 2));
	vec4 g = textureGrad(great_tex, (clamp(q, 0.002, 0.998) + cell) * 0.5, dFdx(uv) * 0.25, dFdy(uv) * 0.33);
	float l = dot(g.rgb, vec3(0.3, 0.5, 0.2));
	vec3 own = mix(ca, cb, smoothstep(-0.5, 0.5, uv.x + uv.y * (h3 - 0.5)));
	own /= max(max(own.r, max(own.g, own.b)), 0.05);
	vec3 c = mix(g.rgb, l * own * 1.7, kind == 3 ? 0.10 : 0.12 + 0.16 * h3);
	c *= 0.85 + 0.8 * l * l;                                                      // (its hottest threads glow)
	return vec4(c, g.a);
}
