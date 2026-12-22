// A scanned vein's hologram (CosmosVeins): its ore body as a glowing glass tube with a
// wireframe over it, seen through the ground - its 3D shape at a glance. Unlit, a faint
// glass skin (its edges brighter) under a bright cage, through the ground; never over a character (the automaton, people:
// their shader marks the stencil - pbr_vc). Bands sweep
// up through it (the scanner's pulse); `k` fades it out at the scan's end. What the
// digger has carved out of it (`cuts`, as you dig) is gone from it.
// Vertex COLOR: the ore's colour, alpha what's left of the vein (a dug-out one dim).
// `wire` 1: the cage's lines (the line surface), 0: the skin.
shader_type spatial;
render_mode unshaded, blend_mix, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#ifndef GAME_TIME_DECL
#define GAME_TIME_DECL
global uniform float game_time;   // (the world's clock: stops while the game is paused - TIME never does; scripts/core/game_clock.gd)
#endif
stencil_mode read, compare_not_equal, 1;

uniform float k = 1.0;
uniform float wire = 0.0;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform vec4 cuts[128];   // the digger's carves near you (CosmosPlanet._send_cuts): planet-local middle, radius
uniform int cut_n = 0;

varying vec3 lpos;

void vertex() {
	lpos = VERTEX;
}

void fragment() {
	float d = texture(depth_tex, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	d = d * 2.0 - 1.0;   // (the web's renderer: OpenGL's depth range)
#endif
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
	float scene = -v.z / v.w;   // (how far what's drawn there is)
	float me = -VERTEX.z;
	bool behind = scene < me - 0.05;   // (under the ground: a little dimmer)
	float band = fract(length(lpos) * 0.35 - game_time * 0.6);
	float pulse = smoothstep(0.0, 0.08, band) * (1.0 - smoothstep(0.08, 0.3, band));
	float left = mix(0.45, 1.0, COLOR.a);
	vec3 c = mix(COLOR.rgb, vec3(1.0, 0.5, 0.12), 0.55);   // (its ore's colour, toward the HUD's orange: a hologram, even of a pale ore)
	c *= 1.0 / max(max(c.r, max(c.g, c.b)), 0.05);   // (at full brightness)
	for (int i = 0; i < cut_n; i++) {   // (inside a carve: dug out - gone from it, as you dig)
		if (length(lpos - cuts[i].xyz) < cuts[i].w * 0.85) {
			discard;
		}
	}
	float far = 1.0 - smoothstep(25.0, 90.0, me);   // (the fine things only near)
	if (wire > 0.5) {
		// (the cage: fine lines, a spark running along them where the pulse passes)
		float spark = step(0.86, fract(dot(lpos, vec3(1.7, 2.3, 1.9)) * 0.6 - game_time * 1.4));
		ALBEDO = mix(c, vec3(1.0), clamp(pulse * 0.7 + spark * 0.5 * far, 0.0, 1.0));
		ALPHA = k * left * (behind ? 0.6 : 0.85) * (0.6 + 0.4 * max(pulse, spark));
	} else {
		float rim = pow(clamp(1.0 - abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.4);
		// (thin scan slices through it, and its grain: motes of ore held in the glass)
		float slice = smoothstep(0.8, 1.0, sin(length(lpos) * 26.0 - game_time * 2.0) * 0.5 + 0.5) * far;
		vec3 cell = floor(lpos * 5.0);
		float mote = step(0.9, fract(sin(dot(cell, vec3(12.9, 78.2, 37.7))) * 4375.5)) * smoothstep(0.32, 0.1, length(fract(lpos * 5.0) - 0.5)) * far;
		ALBEDO = mix(c, vec3(1.0), mote * 0.6);
		ALPHA = k * left * (0.03 + rim * 0.3 + pulse * 0.13 + slice * 0.07 + mote * 0.5) * (behind ? 0.85 : 1.0);
	}
}
