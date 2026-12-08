shader_type spatial;
// A ship's hyperdrive flash (Hyperdrive.npc_flash): a traders' jump out of the
// system or in - a blinding point, rays across it and a streak along its way, on a
// quad turned to face the camera. k: 0 - 1 over its life (bright at once, fading).
render_mode unshaded, cull_disabled, depth_draw_never, blend_add, fog_disabled, shadows_disabled;

instance uniform float k = 0.0;
uniform vec3 tint = vec3(0.7, 0.85, 1.0);
instance uniform vec3 streak_dir = vec3(1.0, 0.0, 0.0);   // (its way, in view space: set at its start)

void vertex() {
	// Billboard: the quad square to the camera, at the node's place and scale.
	float s = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s, INV_VIEW_MATRIX[2] * s, MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float life = 1.0 - smoothstep(0.15, 1.0, k);
	float pop = smoothstep(0.0, 0.06, k);
	float core = exp(-r * r * mix(60.0, 18.0, k)) * 6.0;
	float halo = exp(-r * mix(7.0, 3.5, k)) * 0.8;
	vec2 sd = normalize(streak_dir.xy + vec2(1e-4));
	float along = dot(p, sd);
	float off = length(p - sd * along);
	float streak = exp(-off * off * 900.0) * (1.0 - smoothstep(0.0, mix(0.4, 1.0, k), abs(along))) * 2.5;
	float rays = pow(abs(cos(atan(p.y, p.x) * 3.0)), 24.0) * exp(-r * 4.0) * 0.9;
	float a = (core + halo + streak + rays) * life * pop * (1.0 - smoothstep(0.85, 1.0, r));
	ALBEDO = mix(tint, vec3(1.0), clamp(core * 0.3, 0.0, 1.0)) * a;
}
