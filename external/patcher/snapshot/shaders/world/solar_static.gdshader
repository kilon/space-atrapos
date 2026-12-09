// A solar storm on your eyes (SolarStormLook: a quad over the whole view - `screen` -
// or a panel in Morpheas): what hard radiation does to a camera - grain, single
// pixels struck bright, short bright tracks where a particle crossed the sensor, a
// band of interference rolling down the picture. Added light, growing with the storm.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, blend_add, fog_disabled, skip_vertex_transform;
#ifndef GAME_TIME_DECL
#define GAME_TIME_DECL
global uniform float game_time;   // (the world's clock: stops while the game is paused - TIME never does; scripts/core/game_clock.gd)
#endif

uniform float k = 1.0;              // (how hard it's hitting you)
uniform bool screen = true;         // (over the whole view; off: where its quad stands)
uniform float grain = 1.0;
uniform float speckles = 1.0;       // (pixels struck)
uniform float tracks = 1.0;         // (particles' tracks)
uniform float bands = 1.0;          // (the rolling interference)
uniform float size = 2.0;           // (px: a grain's size)
uniform float rate = 24.0;          // (frames a second it changes at)
uniform float track_len = 0.34;
uniform vec4 tint : source_color = vec4(0.78, 0.9, 1.0, 1.0);

float h(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	if (screen) {
		POSITION = vec4(VERTEX.xy, 1.0, 1.0);
	} else {
		VERTEX = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	}
}

void fragment() {
	float fr = floor(game_time * rate);
	vec2 px = floor(FRAGCOORD.xy / size);
	float g = h(px + vec2(fr * 17.0, fr * 3.0));
	float a = max(g - 0.55, 0.0) * 0.16 * grain;
	a += step(1.0 - 0.004 * speckles * k, h(px * 1.3 + vec2(fr * 3.1, fr * 7.7))) * 0.9;
	float cs = size * 26.0;
	vec2 cell = floor(FRAGCOORD.xy / cs);
	float cr = h(cell + vec2(fr * 5.3, fr * 1.7));
	if (cr > 1.0 - 0.012 * tracks * k) {
		vec2 lp = fract(FRAGCOORD.xy / cs) - 0.5;
		float ang = h(cell + vec2(fr, 9.0)) * 3.14159;
		vec2 d = vec2(cos(ang), sin(ang));
		a += smoothstep(0.035, 0.0, abs(dot(lp, vec2(-d.y, d.x)))) * step(abs(dot(lp, d)), track_len) * 0.8;
	}
	float by = abs(fract(SCREEN_UV.y - game_time * 0.11) - 0.5);
	a += smoothstep(0.05, 0.0, by) * 0.07 * bands * (0.4 + g);
	ALBEDO = tint.rgb * a * k;
	ALPHA = 1.0;
}
