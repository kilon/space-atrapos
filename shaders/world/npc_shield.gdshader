shader_type spatial;
// A fighter's personal shield flaring as it takes a hit (npc_medic.gd): a blue rim about its body, additive, faded by the
// instance's "k" (1 a hit, more when it breaks, 0 gone).
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled;

instance uniform float k = 0.0;
uniform vec3 tint : source_color = vec3(0.35, 0.7, 1.0);

void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);
	float hex = 0.85 + 0.15 * sin(UV.x * 90.0) * sin(UV.y * 50.0);
	ALBEDO = tint;
	ALPHA = clamp(k * (rim * 0.9 + 0.08) * hex, 0.0, 1.0);
}
