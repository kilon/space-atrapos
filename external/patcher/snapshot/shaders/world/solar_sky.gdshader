// A solar storm's sky over a world without air (SolarStormLook: a shell round
// the camera, its inside drawn, added to what's behind it): the horizon glowing
// where the star's particles strike the ground - strongest towards the star -
// curtains of light wavering up from it, the star's glare swollen, and flecks of
// the stream itself racing out from the star across the black sky.
shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, blend_add, fog_disabled;
#ifndef GAME_TIME_DECL
#define GAME_TIME_DECL
global uniform float game_time;   // (the world's clock: stops while the game is paused - TIME never does; scripts/core/game_clock.gd)
#endif

uniform sampler3D noise_tex : filter_linear, repeat_enable;
uniform float k = 1.0;              // (the storm's strength here)
uniform vec3 sun_dir = vec3(0.3, 0.5, 0.8);   // (to the star, the world's)
uniform vec3 up_dir = vec3(0.0, 1.0, 0.0);    // (up where you stand, the world's)
uniform float glow_k = 1.0;         // (the horizon's glow)
uniform float glow_height = 0.16;   // (how high it stands: the sine of its height)
uniform float curtain_k = 1.0;      // (the curtains)
uniform float curtain_scale = 2.4;  // (how many of them round the horizon)
uniform float curtain_speed = 1.0;
uniform float curtain_height = 0.42;
uniform float streak_k = 1.0;       // (the flecks of the stream)
uniform float streak_count = 110.0; // (their lanes round the star)
uniform float streak_speed = 1.0;
uniform float streak_len = 0.1;
uniform float corona_k = 1.0;       // (the star's glare)
uniform float flicker = 0.3;
uniform vec4 col_low : source_color = vec4(0.22, 0.85, 0.66, 1.0);
uniform vec4 col_high : source_color = vec4(0.55, 0.32, 0.95, 1.0);
uniform vec4 col_streak : source_color = vec4(0.8, 0.92, 1.0, 1.0);

varying vec3 v_dir;

void vertex() {
	v_dir = mat3(MODEL_MATRIX) * VERTEX;
}

void fragment() {
	vec3 v = normalize(v_dir);
	float el = dot(v, up_dir);
	vec3 fv = normalize(v - up_dir * el + vec3(1e-5));
	vec3 fs = normalize(sun_dir - up_dir * dot(sun_dir, up_dir) + vec3(1e-5, 0.0, 2e-5));
	float az = dot(fv, fs);
	float sunward = 0.35 + 0.65 * smoothstep(-1.0, 1.0, az);
	float hz = exp(-max(el, 0.0) / glow_height) * smoothstep(-0.3, 0.0, el);
	float aa = atan(dot(fv, cross(up_dir, fs)), az);
	vec2 ring = vec2(cos(aa), sin(aa)) * curtain_scale;
	float cn = texture(noise_tex, vec3(ring, game_time * 0.021 * curtain_speed)).r;
	float cn2 = texture(noise_tex, vec3(ring * 3.3, el * 0.9 - game_time * 0.045 * curtain_speed)).r;
	float curtain = pow(cn, 2.2) * 2.2 * (0.45 + cn2) * smoothstep(0.0, 0.06, el) * exp(-el / curtain_height);
	vec3 col = mix(col_low.rgb, col_high.rgb, smoothstep(0.0, curtain_height, el));
	float fl = 1.0 - flicker * (0.5 + 0.5 * sin(game_time * 6.3 + cn * 23.0));
	vec3 c = col * (hz * glow_k * 0.5 + curtain * curtain_k * 0.42) * sunward * fl;
	float sd = dot(v, sun_dir);
	c += (vec3(1.0, 0.86, 0.7) * pow(max(sd, 0.0), 28.0) * 0.45 + col_low.rgb * pow(max(sd, 0.0), 5.0) * 0.1) * corona_k;
	// (the stream: flecks in lanes round the star, each racing outward from it)
	float s = acos(clamp(sd, -1.0, 1.0));
	vec3 ax1 = normalize(cross(sun_dir, abs(sun_dir.y) < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0)));
	vec3 ax2 = cross(sun_dir, ax1);
	float lanes = atan(dot(v, ax2), dot(v, ax1)) / 6.28318 * streak_count;
	float lr = fract(sin(floor(lanes) * 91.7) * 43758.5453);
	float along = fract(s * (1.6 + lr * 1.4) - game_time * streak_speed * (0.3 + 0.6 * lr) + lr * 13.0);
	float fleck = smoothstep(streak_len, 0.0, along) * step(0.6, fract(lr * 7.31)) * smoothstep(0.42, 0.08, abs(fract(lanes) - 0.5));
	c += col_streak.rgb * fleck * streak_k * 0.5 * smoothstep(0.06, 0.45, s) * (1.0 - smoothstep(1.5, 2.7, s)) * smoothstep(-0.05, 0.08, el);
	ALBEDO = c * k;
	ALPHA = 1.0;
}
