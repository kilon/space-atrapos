shader_type spatial;
// The giant squid (sea_kraken.gd; its look kraken_look.gd): its body rigid (`rigid`), each arm one mesh made
// straight up its +y (0 at its root .. arm_len at its tip, its suckers on its +z side) and bent here - curling
// towards its +z by `curl` radians over its whole length (a wrap round a hull: about pi), writhing as it goes
// (`writhe`: a wave running down it and a sway to the side), `reach` (0 .. 1) how much of it is out of the water
// (the rest drawn folded down into its root). Per arm: instance uniforms - one material for all ten arms.
// COLOR: the albedo (sRGB - made linear here); the skin's chromatophores a flicker of darker red over it, wet
// and glossy.
render_mode cull_back;
#ifndef GAME_TIME_DECL
#define GAME_TIME_DECL
global uniform float game_time;   // (the world's clock: stops while the game is paused - TIME never does; scripts/core/game_clock.gd)
#endif

uniform bool rigid = false;
uniform float arm_len = 1.0;
instance uniform float curl = 0.0;
instance uniform float writhe = 1.0;
instance uniform float phase = 0.0;
instance uniform float reach = 1.0;
instance uniform float flash = 0.0;   // (a hit: a pale flush)

varying vec3 v_obj;

float hash3(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float vnoise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash3(i), hash3(i + vec3(1, 0, 0)), f.x), mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), f.x), mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

// The bend's angle at s (0 .. 1 along it).
float ang(float s) {
	return curl * s + sin(game_time * 1.6 + phase + s * 6.0) * 0.45 * writhe * s;
}

void vertex() {
	v_obj = VERTEX;
	if (!rigid) {
		float s = clamp(VERTEX.y / arm_len, 0.0, 1.0) * clamp(reach, 0.02, 1.0);
		const int N = 14;
		vec2 p = vec2(0.0);   // (y, z)
		float ds = s * arm_len / float(N);
		for (int i = 0; i < N; i++) {
			float a = ang((float(i) + 0.5) / float(N) * s);
			p += vec2(cos(a), sin(a)) * ds;
		}
		float a = ang(s);
		float ca = cos(a);
		float sa = sin(a);
		float side = sin(game_time * 1.1 + phase * 1.7 + s * 4.0) * 0.12 * writhe * s * s * arm_len;
		VERTEX = vec3(VERTEX.x + side, p.x + VERTEX.z * -sa, p.y + VERTEX.z * ca);
		NORMAL = vec3(NORMAL.x, NORMAL.y * ca - NORMAL.z * sa, NORMAL.y * sa + NORMAL.z * ca);
	}
}

void fragment() {
	vec3 c = clamp(COLOR.rgb, vec3(0.0), vec3(1.0));   // (0 .. 1: at a thin face's edge the anti-aliasing reads it past its ends - pow() of less than 0 is no number, a flash in the glow)
	c = mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));   // (sRGB to linear)
	float chroma = vnoise(v_obj * 2.6 + vec3(0.0, game_time * 0.35, 0.0)) * 0.6 + vnoise(v_obj * 7.0) * 0.4;
	c *= mix(0.62, 1.08, chroma);
	ALBEDO = mix(c, vec3(0.85, 0.7, 0.68), flash * 0.5);
	ROUGHNESS = 0.26 + chroma * 0.12;
	SPECULAR = 0.6;
	RIM = 0.25;
	RIM_TINT = 0.6;
}
