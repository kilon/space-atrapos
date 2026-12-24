// The height of what the rain lands on round you, a metre a texel (rain_floor.gd): the ground, a quay, a canal's water, a
// roof. In the particles' own frame (`to_frame`), the texture wrapping round as you go.
uniform sampler2D floor_tex : filter_nearest, repeat_enable;
uniform mat4 to_frame = mat4(1.0);

// `p` (their frame's x, z): x its height, y 1 - or 0 where nothing's known, or an edge runs (a quay's, a wall's): no splash.
vec2 rain_floor(vec2 p) {
	ivec2 i = ivec2(floor(p - 0.5));
	vec2 f = fract(p - 0.5);
	float a = texelFetch(floor_tex, i & ivec2(31), 0).r;
	float b = texelFetch(floor_tex, (i + ivec2(1, 0)) & ivec2(31), 0).r;
	float c = texelFetch(floor_tex, (i + ivec2(0, 1)) & ivec2(31), 0).r;
	float d = texelFetch(floor_tex, (i + ivec2(1, 1)) & ivec2(31), 0).r;
	float lo = min(min(a, b), min(c, d));
	float hi = max(max(a, b), max(c, d));
	return vec2(mix(mix(a, b, f.x), mix(c, d, f.x), f.y), (lo > -9000.0 && hi - lo < 0.6) ? 1.0 : 0.0);
}
