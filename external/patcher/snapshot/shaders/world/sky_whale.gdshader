// A sky whale (CosmosSkyWhale, SkyWhaleLook): one mesh, moving and lit here. Every vertex says how it sways
// (CUSTOM0: its phase, how far, the kind of light it carries, how it moves - 1 the body's slow beat, 2 a fin's
// or the flukes', 3 a tentacle writhing) and what light it carries (1 the body's pattern - rows of lights,
// lamps or stripes along its flanks, a wave running down them; 2 a tentacle - beads of light pulsing down it
// to its end; 3 a fin - its edge and its veins; 4 an eye, a lantern - lit all over). COLOR: its skin.
// The lights are brighter in the dark (`dark`: the deep, the night) and when it sings (`sing`).
shader_type spatial;
render_mode cull_back;
#ifndef GAME_TIME_DECL
#define GAME_TIME_DECL
global uniform float game_time;   // (the world's clock: stops while the game is paused - TIME never does; scripts/core/game_clock.gd)
#endif

uniform float speed = 1.0;
uniform float clock = -1.0;      // (its own time when >= 0: Morpheas's preview; the game: game_time)
uniform float wave = 1.0;        // how hard it swims (fleeing: more)
uniform float dark = 0.0;        // 0 by day .. 1 in the dark
uniform float sing = 0.0;        // 0 .. 1: singing, its lights swelling
uniform float flash = 0.0;       // hit
uniform float pattern = 0.0;     // 0 rows of lights, 1 lamps, 2 stripes
uniform float beat = 0.0;        // its own time's offset (no two alike)
uniform vec4 glow_color : source_color = vec4(0.25, 0.95, 1.0, 1.0);
uniform vec4 glow_color2 : source_color = vec4(0.3, 0.5, 1.0, 1.0);

varying vec4 v_c;
varying vec3 v_obj;

float hash(vec3 p) {
	return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

float vnoise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y);
	float b = mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y);
	return mix(a, b, f.z);
}

void vertex() {
	v_c = CUSTOM0;
	v_obj = VERTEX;
	float ph = CUSTOM0.x;
	float amp = CUSTOM0.y * wave;
	int g = int(CUSTOM0.w + 0.5);
	float t = ((clock < 0.0 ? game_time : clock) + beat) * speed;
	if (g == 1) {
		VERTEX.y += sin(t * 0.8 - ph) * amp;
	} else if (g == 2) {
		VERTEX.y += sin(t * 0.8 - ph) * amp;
		VERTEX.z += cos(t * 0.8 - ph) * amp * 0.25;
	} else if (g == 3) {
		VERTEX.x += sin(t * 0.62 - ph) * amp;
		VERTEX.y += cos(t * 0.5 - ph * 1.3) * amp * 0.6;
		VERTEX.z += sin(t * 0.37 - ph * 0.7) * amp * 0.35;
	}
}

void fragment() {
	vec3 vert_c = clamp(COLOR.rgb, vec3(0.0), vec3(1.0));   // (at a thin face's edge the anti-aliasing reads it past its ends - far over 1 or under 0: a flash in the glow)
	float t = ((clock < 0.0 ? game_time : clock) + beat) * speed;
	float n = vnoise(v_obj * 28.0) * 0.5 + vnoise(v_obj * 110.0) * 0.3 + vnoise(v_obj * 420.0) * 0.2;
	ALBEDO = vert_c * (0.7 + 0.6 * n);
	ROUGHNESS = 0.5 - 0.15 * n;
	METALLIC = 0.0;
	SPECULAR = 0.6;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	int kind = int(v_c.z + 0.5);
	float e = 0.0;
	vec3 gc = glow_color.rgb;
	if (kind == 1) {
		// (the body: its lights along the flanks - not its back's ridge, not its belly's keel - a wave down them)
		float side = abs(UV.y - 0.5) * 2.0;                       // 1 the back's ridge .. 0 the belly's keel
		float flank = smoothstep(0.12, 0.3, side) * (1.0 - smoothstep(0.62, 0.8, side));
		float run = 0.5 + 0.5 * sin(UV.x * 16.0 - t * 1.3);
		float body = smoothstep(0.03, 0.12, UV.x) * (1.0 - smoothstep(0.86, 0.97, UV.x));
		if (pattern < 0.5) {
			vec2 cell = fract(vec2(UV.x * 52.0, side * 9.0)) - 0.5;
			float spot = smoothstep(0.34, 0.1, length(cell * vec2(1.0, 0.7)));
			float pick = step(0.35, hash(vec3(floor(UV.x * 52.0), floor(side * 9.0), 3.0)));
			e = spot * pick * flank * (0.35 + 0.65 * run * run);
			e += (1.0 - smoothstep(0.004, 0.012, abs(side - 0.46))) * 0.5 * (0.3 + 0.7 * run);   // (the line down its side)
		} else if (pattern < 1.5) {
			vec2 cell = fract(vec2(UV.x * 15.0, side * 3.0 + 0.2)) - 0.5;
			float spot = smoothstep(0.3, 0.06, length(cell * vec2(1.0, 0.8)));
			e = spot * flank * (0.45 + 0.55 * run);
			gc = mix(glow_color.rgb, glow_color2.rgb, step(0.5, fract(floor(UV.x * 15.0) * 0.5)));
		} else {
			float s = sin(UV.x * 70.0 + sin(side * 9.0) * 1.6);
			e = smoothstep(0.55, 0.95, s) * flank * (0.3 + 0.7 * run);
			gc = mix(glow_color.rgb, glow_color2.rgb, 0.5 + 0.5 * sin(UV.x * 9.0 - t * 0.4));
		}
		e *= body;
	} else if (kind == 2) {
		float bead = pow(max(sin(UV.x * 11.0 - t * 1.9 + v_c.x), 0.0), 8.0);
		e = 0.12 + bead * (0.5 + 1.2 * UV.x) + smoothstep(0.9, 1.0, UV.x) * 0.8;
		gc = mix(glow_color.rgb, glow_color2.rgb, UV.x * 0.7);
	} else if (kind == 3) {
		float vein = smoothstep(0.75, 1.0, sin(UV.x * 26.0)) * 0.25;
		e = (smoothstep(0.82, 1.0, UV.x) * 0.9 + vein) * smoothstep(0.1, 0.5, UV.y) * (0.6 + 0.4 * sin(t * 0.9 - UV.y * 5.0));
		gc = glow_color2.rgb;
	} else if (kind == 4) {
		e = 1.6 + 0.5 * sin(t * 1.1 + v_c.x);
	}
	float lift = (0.45 + 2.6 * dark) * (1.0 + sing * 1.6 * (0.6 + 0.4 * sin(t * 3.0 - UV.x * 12.0)));
	EMISSION = gc * e * lift + gc * rim * 0.05 * (1.0 + 2.0 * dark) + vec3(1.0, 0.3, 0.2) * flash;
}
