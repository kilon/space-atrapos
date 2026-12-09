// A skylight's shaft of daylight down into a cavern (CaveLook.shaft_material): a soft beam, brightest at its edges'
// middle and fading towards its foot, motes of dust drifting through it. Added light, no depth written; `strength`
// with the day (CosmosVoxels).
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#ifndef GAME_TIME_DECL
#define GAME_TIME_DECL
global uniform float game_time;   // (the world's clock: stops while the game is paused - TIME never does; scripts/core/game_clock.gd)
#endif

uniform float strength = 1.0;
uniform vec4 tint : source_color = vec4(1.0, 0.93, 0.78, 1.0);
uniform sampler3D noise_tex : filter_linear_mipmap, repeat_enable;

varying vec3 v_p;

void vertex() {
	v_p = VERTEX;
}

void fragment() {
	float t = UV.y;
	float facing = abs(dot(normalize(NORMAL), VIEW));
	float soft = pow(facing, 1.6);   // (its middle seen through the most of it: the beam's body, not its rim)
	float dust = texture(noise_tex, v_p * 0.08 + vec3(0.0, game_time * 0.01, 0.0)).r;
	float motes = smoothstep(0.82, 0.95, texture(noise_tex, v_p * 0.9 + vec3(game_time * 0.02, game_time * 0.05, 0.0)).r);
	float fade = smoothstep(0.0, 0.08, t) * (1.0 - smoothstep(0.55, 1.0, t));
	ALBEDO = tint.rgb * (0.06 * soft * (0.6 + 0.8 * dust) + motes * 0.12) * fade * strength;
}
