// An enemy's awareness shown (npc_awareness.gd): an overlay over its body's own surfaces (material_overlay) - a glow
// strongest at its outline (the rim, where the surface turns away from you) with a faint fill, pulsing slowly, faded out
// by aw_k (1 -> 0 over the flash, a Tween's). Added over the scene, unshaded: one shared material a colour.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, fog_disabled, shadows_disabled;

uniform vec4 tint : source_color = vec4(1.0, 0.8, 0.1, 1.0);
uniform float pulse_hz = 1.1;      // slow blinks a second
instance uniform float aw_k = 0.0;

void fragment() {
	float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	rim = rim * rim * rim;
	float pulse = 0.55 + 0.45 * sin(TIME * 6.2831853 * pulse_hz);
	ALBEDO = tint.rgb * (rim * 2.2 + 0.12) * pulse * aw_k;
}
