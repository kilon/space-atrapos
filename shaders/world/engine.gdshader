// A ship's engine light (CosmosShip): the nozzle's glow (a camera-facing
// quad) or its plume (a cone, brightest at the nozzle), both by the thrust
// (instance parameter `level`).
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add, fog_disabled;
#ifndef GAME_TIME_DECL
#define GAME_TIME_DECL
global uniform float game_time;   // (the world's clock: stops while the game is paused - TIME never does; scripts/core/game_clock.gd)
#endif

global uniform float more_thrust_flick;   // (the Animation editor's engine glow clip: a flicker of the light, 0 - today's: its value at full throttle, 1)
global uniform float more_thrust_flick_lo;     // (... and at throttle 0.5, 1.6 (boosting) and 2.2 (cruise): the flicker is a curve over the throttle)
global uniform float more_thrust_flick_boost;
global uniform float more_thrust_flick_cruise;

instance uniform float level = 0.5;
uniform bool glow = true;
uniform vec4 tint : source_color = vec4(0.45, 0.75, 1.0, 1.0);

// The flicker's curve over the throttle `k`: through its samples at 0.5, 1, 1.6, 2.2 (flat beyond them).
float flick_at(float k) {
	float f = mix(more_thrust_flick_lo, more_thrust_flick, smoothstep(0.5, 1.0, k));
	f = mix(f, more_thrust_flick_boost, smoothstep(1.0, 1.6, k));
	return mix(f, more_thrust_flick_cruise, smoothstep(1.6, 2.2, k));
}

void vertex() {
	if (glow) {
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	}
}

void fragment() {
	float a;
	if (glow) {
		float r = length(UV * 2.0 - 1.0);
		a = exp(-r * r * 5.0) * smoothstep(1.0, 0.8, r);
	} else {
		float along = UV.y;                       // 0 at the wide end (the nozzle)
		float across = abs(UV.x * 2.0 - 1.0);
		a = (1.0 - along) * (1.0 - along) * 0.6 * (0.5 + 0.5 * sin(UV.x * TAU * 3.0 + game_time * 40.0) * 0.2);
	}
	ALBEDO = mix(tint.rgb, vec3(1.0), a * 0.5) * a * clamp(level, 0.0, 2.5) * (1.0 + flick_at(level) * 0.5 * sin(game_time * 37.0 + MODEL_MATRIX[3].x * 3.1));
}
