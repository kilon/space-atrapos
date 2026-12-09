// What a twister carries (TwisterLook: GPU particles in the twister's own space):
// dust boiling round its foot and debris flung round and up it - each mote's
// path worked out from its number and the clock alone (round the funnel, rising,
// drawn in then thrown out, born again at the ground), so nothing is kept
// between frames and all of them fly from the first one.
// COLOR: its colour and how solid; CUSTOM.x: its turn (the billboard's), .y: 0 a soft puff of dust .. 1 a hard bit.
shader_type particles;
#ifndef GAME_TIME_DECL
#define GAME_TIME_DECL
global uniform float game_time;   // (the world's clock: stops while the game is paused - TIME never does; scripts/core/game_clock.gd)
#endif

uniform float height = 350.0;       // (m: the funnel's, ground to cloud)
uniform float r0 = 16.0;            // (m: the funnel's radius at the ground)
uniform float k = 1.0;              // (its strength)
uniform float spin = 1.0;
uniform float seed = 0.0;
uniform float dust_share = 0.62;    // (how many of them are dust; the rest debris)
uniform float dust_reach = 4.6;     // (funnel radii: how far out the dust boils)
uniform float dust_rise = 3.4;      // (funnel radii: how high)
uniform float dust_size = 1.0;
uniform float debris_reach = 3.2;   // (funnel radii: how far out the debris flies)
uniform float debris_rise = 0.34;   // (of the funnel's height: how high)
uniform float debris_size = 1.0;
uniform float pace = 1.0;           // (how fast they go round and up)
uniform float flicker = 0.0;        // (embers: their glow wavering)
uniform vec4 dust = vec4(0.36, 0.3, 0.24, 0.5);
uniform vec4 debris : source_color = vec4(0.1, 0.09, 0.08, 0.95);
uniform vec4 body = vec4(0.2, 0.2, 0.21, 1.0);   // (the funnel's: what it's carried up colours them)

float rnd(float n) {
	return fract(sin(n * 12.9898 + seed * 3.7) * 43758.5453);
}

void start() {
	TRANSFORM = mat4(1.0);
	VELOCITY = vec3(0.0);
}

void process() {
	float id = float(INDEX);
	float a = rnd(id + 0.1);
	float b = rnd(id + 17.3);
	float c = rnd(id + 41.7);
	float d = rnd(id + 73.9);
	float e = rnd(id + 113.1);
	bool is_dust = a < dust_share;
	float rate = (is_dust ? mix(0.1, 0.22, b) : mix(0.07, 0.19, b)) * pace;
	float ph = fract(c + game_time * rate);   // (its life: 0 born at the ground .. 1 gone)
	float grow = mix(0.5, 1.0, smoothstep(0.0, 0.7, k));
	float hgt;
	float rad;
	float om;
	float size;
	vec4 col;
	if (is_dust) {
		hgt = r0 * dust_rise * pow(ph, 1.4) * (0.4 + 0.6 * d);
		rad = r0 * grow * mix(1.0, dust_reach, pow(d, 0.7)) * (1.0 - 0.35 * ph);
		om = 0.9 * r0 / max(rad, 1.0) * mix(0.7, 1.3, e);
		size = r0 * mix(0.5, 1.25, e) * (0.6 + 0.8 * ph) * dust_size * grow;
		col = vec4(mix(dust.rgb, body.rgb, 0.25 * ph), dust.a * sin(ph * 3.14159) * (0.5 + 0.5 * e));
	} else {
		float up = pow(ph, 0.8);
		hgt = height * debris_rise * up * (0.35 + 0.65 * d);
		float wide = 1.0 + 1.8 * hgt / max(height, 1.0) * 3.0;   // (the funnel widening as they rise)
		rad = r0 * grow * wide * mix(0.9, debris_reach, d * d) * (1.0 + 0.6 * smoothstep(0.6, 1.0, ph));   // (thrown out at the end)
		om = 1.5 * r0 / max(rad, 1.0) * mix(0.6, 1.4, e);
		size = mix(0.25, 1.1, e * e) * debris_size;
		float fl = 1.0 - flicker * (0.5 + 0.5 * sin(game_time * (6.0 + 9.0 * e) + id));
		col = vec4(mix(debris.rgb, body.rgb, 0.2) * fl, debris.a * smoothstep(0.0, 0.08, ph) * (1.0 - smoothstep(0.85, 1.0, ph)));
	}
	float ang = d * 6.28318 + e * 40.0 + spin * game_time * om * 2.2 * pace;
	float bob = sin(game_time * (1.1 + e) + id) * r0 * 0.12;
	vec3 pos = vec3(cos(ang) * rad, max(hgt + bob, 0.05), sin(ang) * rad);
	TRANSFORM = mat4(vec4(size, 0.0, 0.0, 0.0), vec4(0.0, size, 0.0, 0.0), vec4(0.0, 0.0, size, 0.0), vec4(pos, 1.0));
	COLOR = vec4(col.rgb, col.a * smoothstep(0.02, 0.2, k));
	CUSTOM = vec4(e * 6.28318 + game_time * (is_dust ? 0.15 : 2.5 * (e - 0.5)), is_dust ? 0.0 : 1.0, ph, 0.0);
}
