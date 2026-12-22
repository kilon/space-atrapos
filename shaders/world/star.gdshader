// A star in the 3D game (CosmosStar): its surface boiling (the 3D noise at
// two scales, drifting), hot in the middle and darker at the limb.
shader_type spatial;
render_mode unshaded, cull_back, fog_disabled;
#ifndef GAME_TIME_DECL
#define GAME_TIME_DECL
global uniform float game_time;   // (the world's clock: stops while the game is paused - TIME never does; scripts/core/game_clock.gd)
#endif

uniform sampler3D noise_tex : filter_linear, repeat_enable;
uniform vec4 c_dark : source_color = vec4(0.6, 0.2, 0.02, 1.0);
uniform vec4 c_mid : source_color = vec4(1.0, 0.6, 0.15, 1.0);
uniform vec4 c_hot : source_color = vec4(1.0, 0.95, 0.75, 1.0);
uniform float brightness = 1.6;

varying vec3 v_obj;

void vertex() {
	v_obj = VERTEX;
}

float nz(vec3 p) { return textureLod(noise_tex, p, 0.0).r; }

void fragment() {
	vec3 d = normalize(v_obj);
	float t = game_time * 0.012;
	// (its surface: cells of hot gas in a net of threads, whole regions of them darker or alight, all slowly churning)
	vec3 w = vec3(nz(d * 1.3 + t), nz(d * 1.3 + 0.4 - t), nz(d * 1.3 + 0.7)) - 0.5;
	vec3 q = d + w * 0.22;
	float big = nz(q * 1.1 + vec3(0.0, t * 0.5, 0.0));
	float mid = nz(q * 3.7 - vec3(t, 0.0, t * 0.6));
	float fine = nz(q * 11.0 + vec3(0.0, t * 2.2, 0.0));
	float web = pow(clamp(1.0 - abs(mid * 2.0 - 1.0) * 1.7, 0.0, 1.0), 4.0) * 0.6 + pow(clamp(1.0 - abs(fine * 2.0 - 1.0) * 1.7, 0.0, 1.0), 3.0) * 0.4;
	float n = big * 0.35 + mid * 0.35 + fine * 0.3;
	float active = smoothstep(0.58, 0.8, nz(q * 1.9 + vec3(0.3, 0.0, t)));   // (the active regions: arcs burning white)
	float spot = smoothstep(0.66, 0.8, nz(q * 2.3 + 0.6)) * (1.0 - active);  // (spots: dark hearts)
	float mu = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 col = mix(c_dark.rgb, c_mid.rgb, smoothstep(0.32, 0.62, n));
	col = mix(col, c_hot.rgb, clamp(web * 0.32 + active * (0.3 + web), 0.0, 1.0));
	col *= 1.0 - spot * 0.7;
	float rim = pow(1.0 - mu, 3.5);
	col = mix(col, mix(c_mid.rgb, c_hot.rgb, 0.45), rim * 0.85);             // (its edge: the thin air of it aglow)
	ALBEDO = col * brightness * (0.42 + 0.22 * mu + rim * 0.75 + active * web * 1.4);
}
