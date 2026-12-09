// A spell's streak of light - a lightning arc, a beam (spell_look.gd's ribbons): a white-hot core across the
// ribbon's middle (UV.y), a coloured halo falling off to its edges, added over the scene. Per instance: `fade`
// (the flash dying) and `flicker` (the arc's stutter).
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add, fog_disabled;
#ifndef GAME_TIME_DECL
#define GAME_TIME_DECL
global uniform float game_time;   // (the world's clock: stops while the game is paused - TIME never does; scripts/core/game_clock.gd)
#endif

uniform vec4 tint : source_color = vec4(0.55, 0.72, 1.0, 1.0);
uniform float intensity = 3.0;
uniform float core_width = 0.3;     // the hot core's share of the ribbon's width
instance uniform float fade = 1.0;
instance uniform float flicker = 0.0;

void fragment() {
	float x = abs(UV.y * 2.0 - 1.0);
	float core = smoothstep(core_width, 0.0, x);
	float halo = exp(-x * x * 5.0) * 0.6 + exp(-x * 14.0) * 0.4;
	float wobble = 1.0 - flicker * (0.5 + 0.5 * sin(game_time * 90.0 + UV.x * 23.0));
	vec3 hot = mix(tint.rgb, vec3(1.0), 0.8);
	ALBEDO = (tint.rgb * halo + hot * core * 1.4) * intensity * fade * wobble;
}
