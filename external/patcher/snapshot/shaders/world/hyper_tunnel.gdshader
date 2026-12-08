shader_type spatial;
// The hyperdrive's tunnel (scripts/world/space/hyper_tunnel.gd): the inside of a long
// tube round the camera, its walls streaked with starlight rushing past - each lane of
// it a thin line of light, dashes of it racing toward you - the far end glowing; at
// the end (k_out) the destination star's light floods it from the far end.
// UV: x round the tube, y along it (0 by the camera, 1 the far end).
render_mode unshaded, cull_disabled, depth_draw_never, blend_add, fog_disabled;

uniform float time_s = 0.0;
uniform float speed = 1.0;        // how fast the light rushes past
uniform float k_in = 1.0;         // 0 - 1: the streaks drawn out of the dark
uniform float k_out = 0.0;        // 0 - 1: the star's light flooding in
uniform vec3 tint = vec3(0.62, 0.78, 1.0);
uniform vec3 warm = vec3(1.0, 0.86, 0.7);
uniform vec3 star_col = vec3(1.0, 0.92, 0.75);
uniform float lanes = 220.0;

float hash(float n) {
	return fract(sin(n * 127.1) * 43758.5453);
}

void fragment() {
	vec2 uv = UV;
	float lane = floor(uv.x * lanes);
	float h = hash(lane);
	float h2 = hash(lane + 17.31);
	float h3 = hash(lane * 3.7 + 5.1);
	float across = fract(uv.x * lanes) - 0.5;
	float width = mix(0.05, 0.22, h2 * h2);
	float line = smoothstep(width, 0.0, abs(across));
	// Dashes racing toward the camera (y falling), each lane its own pace and length.
	float y = uv.y * mix(2.0, 7.0, h) + time_s * speed * mix(0.7, 1.8, h2);
	float cell = floor(y);
	float d = fract(y);
	float len = mix(0.25, 0.95, hash(cell + lane * 0.37));
	float dash = smoothstep(0.0, 0.04, d) * (1.0 - smoothstep(len * 0.6, len, d));
	float lit = step(0.42, hash(cell * 1.7 + lane * 9.13));
	float bright = mix(0.4, 2.4, h3 * h3);
	vec3 col = mix(tint, warm, smoothstep(0.55, 1.0, h2));
	// Nearest the camera the streaks blur wide and dim; far off they merge into a glow.
	float near = smoothstep(0.0, 0.12, uv.y);
	float far = 1.0 - smoothstep(0.55, 1.0, uv.y);
	vec3 e = col * line * dash * lit * bright * near * far * k_in;
	// A faint sheen on the walls, so the tube reads as a space, not lines on black.
	e += tint * 0.035 * (0.5 + 0.5 * sin(uv.x * 6.2832 * 3.0 + time_s * 0.7)) * near * k_in;
	// The far end's glow; at the end the star's light floods back along the tube.
	float glow = pow(uv.y, mix(9.0, 0.35, k_out));
	e += mix(tint, star_col, k_out) * glow * (0.6 + 5.0 * k_out) * k_in;
	ALBEDO = e;   // (unshaded: the colour as it is - over 1 it blooms)
}
