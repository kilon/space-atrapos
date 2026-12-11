// The Labyrinth cavern's glow-worms (GlowwormLook): a worm's light pulses; a thread, and the drops of light on it, dangle
// from the roof (INSTANCE_CUSTOM: x how far down its thread - a drop's; y the worm's own phase; z its thread's length).
// The Animation editor's "glowworms" clip sets the globals (pulse, dangle, their pace); the preview sets the uniforms of its
// own (pulse_amp / sway_amp / clock >= 0 - not the globals', which are the game's).
shader_type spatial;
#ifndef GAME_TIME_DECL
#define GAME_TIME_DECL
global uniform float game_time;   // (the world's clock: stops while the game is paused - TIME never does; scripts/core/game_clock.gd)
#endif

global uniform float more_gw_pulse;      // (the glow's pulse, a multiplier: 1 - the default motion, 0 - steady)
global uniform float more_gw_pulse_t;    // (... and its integrated pace: seconds added to its clock)
global uniform float more_gw_sway;       // (the dangle's multiplier)
global uniform float more_gw_sway_t;

uniform int mode = 0;                    // 0 a worm, 1 a thread, 2 a drop
uniform vec4 albedo : source_color = vec4(0.75, 0.95, 0.9, 1.0);
uniform vec3 glow_col : source_color = vec3(0.32, 0.92, 1.0);
uniform float energy = 1.0;
uniform float roughness = 0.5;
uniform float pulse_amp = -1.0;
uniform float sway_amp = -1.0;
uniform float clock = -1.0;         // (the pulse's clock; sway_clock the dangle's)
uniform float sway_clock = -1.0;

varying float v_ph;

void vertex() {
	v_ph = INSTANCE_CUSTOM.y * 6.2831;
	float sw = sway_amp >= 0.0 ? sway_amp : more_gw_sway;
	if (mode > 0 && sw != 0.0) {
		float st = sway_clock >= 0.0 ? sway_clock : game_time + more_gw_sway_t;
		float depth = mode == 1 ? clamp(0.5 - VERTEX.y, 0.0, 1.0) : INSTANCE_CUSTOM.x;
		float disp = sw * INSTANCE_CUSTOM.z * depth * depth * 0.05 / max(length(MODEL_MATRIX[0].xyz), 0.01);
		VERTEX.x += sin(st * 0.8 + v_ph) * disp;
		VERTEX.z += cos(st * 0.63 + v_ph * 1.3) * disp;
	}
}

void fragment() {
	float pa = pulse_amp >= 0.0 ? pulse_amp : more_gw_pulse;
	float pt = clock >= 0.0 ? clock : game_time + more_gw_pulse_t;
	ALBEDO = albedo.rgb;
	ROUGHNESS = roughness;
	EMISSION = glow_col * energy * max(1.0 + 0.35 * pa * sin(pt * 1.3 + v_ph), 0.0);
}
