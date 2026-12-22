// The air round a star (StarLook's near glow): its light falling off, streamers standing out from its edge, loops of
// fire along it - licking slowly. A camera-facing quad like glow.gdshader; `limb`: the star's edge (x the quad's half).
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add, fog_disabled;
#ifndef GAME_TIME_DECL
#define GAME_TIME_DECL
global uniform float game_time;
#endif

uniform vec4 tint : source_color = vec4(1.0, 0.9, 0.6, 1.0);
uniform vec4 hot : source_color = vec4(1.0, 0.95, 0.75, 1.0);
uniform float intensity = 1.0;
uniform float core = 0.2;
uniform float limb = 0.2;
uniform sampler3D noise_tex : filter_linear, repeat_enable;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
}

void fragment() {
	vec2 uv = UV * 2.0 - 1.0;
	float r = length(uv);
	vec2 a = uv / max(r, 1e-4);
	float h = (r - limb) / limb;                 // (over its edge, x its radius)
	float t = game_time * 0.012;
	float ray = texture(noise_tex, vec3(a * 0.9, t * 0.7)).r * 0.6 + texture(noise_tex, vec3(a * 2.9, t + 0.4)).r * 0.4;
	float g = exp(-max(h, 0.0) * 1.5) * 0.34 * (0.6 + 0.7 * smoothstep(0.3, 0.75, ray)) + exp(-max(h, 0.0) * 7.0) * 0.55;
	// (the loops: threads of a noise wrapped round its edge, only close to it, only where it's stirred)
	vec3 p = vec3(a * (1.5 + h * 0.5), h * 1.3 - t * 1.5);
	float th = pow(clamp(1.0 - abs(texture(noise_tex, p * 1.5).r * 2.0 - 1.0) * 2.0, 0.0, 1.0), 5.0)
		+ 0.6 * pow(clamp(1.0 - abs(texture(noise_tex, p * 3.9 + 0.3).r * 2.0 - 1.0) * 2.0, 0.0, 1.0), 5.0);
	float stir = smoothstep(0.42, 0.7, texture(noise_tex, vec3(a * 0.8, 0.6 + t * 0.3)).r);
	float fire = th * exp(-max(h, 0.0) * mix(20.0, 8.5, stir)) * step(0.0, h) * (0.5 + 1.3 * stir);
	float edge = smoothstep(1.0, 0.7, r);
	ALBEDO = (tint.rgb * g + mix(tint.rgb, hot.rgb, 0.35) * fire * 1.5) * intensity * edge;
}
