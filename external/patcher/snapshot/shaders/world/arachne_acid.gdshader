// Arachne's spit (ArachneLook.acid_material; CosmosArachne): a cloud of acid flung at your ship - a card (QuadMesh, UV
// 0..1) turned to the camera, billowing in clumps (the noise, churning), sickly green, glowing in the dark; `amount`
// thins it away. Its size is the node's scale.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#ifndef GAME_TIME_DECL
#define GAME_TIME_DECL
global uniform float game_time;   // (the world's clock: stops while the game is paused - TIME never does; scripts/core/game_clock.gd)
#endif

uniform sampler3D noise_tex : filter_linear, repeat_enable;
uniform vec3 col : source_color = vec3(0.55, 1.0, 0.12);
uniform float energy = 1.6;
instance uniform float amount = 0.0;   // 0 .. 1: how much of it there is now
instance uniform float swirl = 0.0;    // its own seed: no two clouds alike

void vertex() {
	float s = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s, INV_VIEW_MATRIX[2] * s, MODEL_MATRIX[3]);
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q);
	float n = texture(noise_tex, vec3(UV * 1.7 + swirl, game_time * 0.18 + swirl)).r * 0.6
		+ texture(noise_tex, vec3(UV * 4.3 - swirl, game_time * 0.31)).r * 0.4;
	float body = smoothstep(0.3, 0.62, n + (1.0 - r) * 0.55 - 0.25) * (1.0 - smoothstep(0.55, 1.0, r));
	float core = smoothstep(0.55, 0.85, n) * (1.0 - smoothstep(0.0, 0.7, r));
	ALBEDO = col * energy * (0.35 + 0.9 * n + 0.8 * core);
	ALPHA = clamp(body * amount * 0.85, 0.0, 1.0);
}
