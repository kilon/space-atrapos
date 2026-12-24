// The rain further off (WeatherLook.rain_veil: three rings round you, open above): past where the drops are drawn one by one,
// streaks too fine to tell apart, thicker and thinner in drifting curtains, hidden behind what's nearer. The sky's light only.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled, fog_disabled;

global uniform float game_time;      // (stops while paused - scripts/core/game_clock.gd)
uniform vec3 sky = vec3(0.3, 0.32, 0.36);
uniform float amount = 1.0;
uniform vec3 lean = vec3(0.0);       // (its own frame: how far it's blown a metre fallen)
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform sampler3D noise_tex : filter_linear, repeat_enable;

varying vec3 v_q;
varying float v_r;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void vertex() {
	v_r = length(VERTEX.xz);
	v_q = vec3(UV.x, VERTEX.y, 0.0);
	VERTEX.xz -= lean.xz * VERTEX.y;
}

float streaks(float u, float y, float fall, float len, float seed) {
	float col = floor(u);
	float h = hash(vec2(col, seed));
	float f = (y + game_time * fall * (0.85 + 0.3 * h)) / len + h * 17.0;
	float on = step(0.45, hash(vec2(col, floor(f) + seed)));
	float t = fract(f);
	float x = fract(u) * 2.0 - 1.0;
	return on * t * (1.0 - t) * 4.0 * exp(-x * x * 3.0);
}

void fragment() {
	float n = floor(6.2831853 * v_r / (0.0022 * v_r + 0.012));   // (columns: a couple of pixels each)
	float s = streaks(v_q.x * n, v_q.y, 21.0, 1.6 + v_r * 0.05, v_r);
	float ang = v_q.x * 6.2831853;
	vec3 at = vec3(cos(ang), 0.0, sin(ang)) * v_r / 60.0 + vec3(0.0, v_q.y / 110.0 + game_time * 0.12, game_time * 0.03);
	float curtain = smoothstep(0.3, 0.7, texture(noise_tex, at).r);
	float low = smoothstep(-0.5 * v_r, -0.1 * v_r, v_q.y);
	float high = 1.0 - smoothstep(0.5 * v_r, 1.3 * v_r, v_q.y);
	// (let go softly where it meets the ground and the walls: no edge)
	vec4 b = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_tex, SCREEN_UV).r, 1.0);
	float gap = smoothstep(0.0, 0.45 * v_r, VERTEX.z - b.z / b.w);
	ALBEDO = sky;
	ALPHA = clamp(amount * (0.035 + s * 0.13) * mix(0.25, 1.0, curtain) * low * high * gap, 0.0, 1.0);
}
