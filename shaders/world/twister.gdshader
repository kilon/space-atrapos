// A twister's funnel (TwisterLook: one mesh of three shells - the funnel's body,
// a haze round it, the skirt of dust at its foot - a column of unit height, its
// radius in units of the funnel's own at the ground; the node's scale makes it
// its size): bent and swaying along its height, its skin boiling with the 3D
// noise turning round it, thin as a rope when it's weak; streaked the way it
// spins, soft at its edges (no outline: it fades where its skin turns away),
// lit by the sun and the sky like the cloud it hangs from, veiled by the air
// with distance. A fire whirl glows from inside.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
#ifndef GAME_TIME_DECL
#define GAME_TIME_DECL
global uniform float game_time;   // (the world's clock: stops while the game is paused - TIME never does; scripts/core/game_clock.gd)
#endif

uniform sampler3D noise_tex : filter_linear, repeat_enable;
uniform float k = 1.0;              // (its strength: 0 a rope .. 1 full grown)
uniform float spin = 1.0;           // (1 anticlockwise, -1 clockwise)
uniform float seed = 0.0;
uniform vec2 lean = vec2(0.0);      // (its top carried off its foot: funnel radii, across the ground)
uniform float bend = 2.4;           // (how far it snakes: funnel radii)
uniform float bends = 4.2;          // (how many turns of it along its height)
uniform float rough = 0.42;         // (how ragged its skin)
uniform float turn = 1.0;           // (how fast its streaks go round)
uniform float streaks = 1.0;        // (how strongly it's streaked)
uniform float density = 1.0;        // (how solid the funnel)
uniform float haze_k = 0.32;        // (how thick the haze round it)
uniform float skirt_k = 0.8;        // (how thick the dust at its foot)
uniform float edge = 0.5;           // (how soft its outline)
uniform vec4 tint = vec4(0.2, 0.2, 0.21, 1.0);    // (the funnel)
uniform vec4 dust = vec4(0.36, 0.3, 0.24, 1.0);   // (the skirt)
uniform vec4 glow : source_color = vec4(0.0, 0.0, 0.0, 1.0);     // (its own light: a fire whirl's)
uniform float glow_k = 0.0;
uniform vec3 sun_dir = vec3(0.3, 0.8, 0.5);                      // (to the star, the world's)
uniform vec4 sun_col = vec4(1.0, 0.97, 0.93, 1.0);
uniform vec4 ambient = vec4(0.4, 0.43, 0.48, 1.0);
uniform vec4 air : source_color = vec4(0.6, 0.66, 0.74, 0.0003); // (the air's veil: its colour, how thick a metre)

varying float v_shell;
varying float v_h;
varying float v_ang;
varying float v_lit;
varying float v_len;

void vertex() {
	float shell = UV2.x;
	vec3 v = VERTEX;
	float sx = length(MODEL_MATRIX[0].xyz);
	float sy = max(length(MODEL_MATRIX[1].xyz), 0.001);
	if (shell > 1.5) {
		v.y *= sx / sy;   // (the skirt: as high as it's wide, whatever the funnel's height)
	}
	float h = v.y;
	float ang = atan(v.z, v.x);
	float rad = length(v.xz);
	if (shell < 1.5) {
		rad *= mix(mix(0.1, 1.0, h * h), 1.0, smoothstep(0.0, 0.85, k));   // (weak: a rope, thin below)
	} else {
		rad *= mix(0.45, 1.0, smoothstep(0.0, 0.7, k));
	}
	float len = h * sy / max(sx, 0.001);   // (its height here in funnel radii)
	vec3 np = vec3(cos(ang + spin * game_time * 0.5), len * 0.16 - game_time * 0.04, sin(ang + spin * game_time * 0.5));
	float nz = textureLod(noise_tex, np * 0.55 + vec3(seed), 0.0).r - 0.5;
	rad *= 1.0 + nz * rough * (shell > 0.5 ? 1.7 : 1.0);
	float sway = mix(2.4, 1.0, smoothstep(0.0, 0.9, k));   // (weaker: more sinuous)
	float w = h * (1.0 - 0.6 * h) * 2.2;
	vec2 c = vec2(sin(h * bends + game_time * 0.31 + seed * 6.0), cos(h * bends * 0.8 + game_time * 0.23 + seed * 9.0)) * bend * sway * w + lean * h;
	if (shell > 1.5) {
		c *= 0.0;
	}
	VERTEX = vec3(cos(ang) * rad + c.x, h, sin(ang) * rad + c.y);
	vec3 n = normalize(vec3(cos(ang), shell > 1.5 ? 0.5 : -0.22, sin(ang)));
	NORMAL = n;
	v_lit = dot(normalize(mat3(MODEL_MATRIX) * n), sun_dir);
	v_shell = shell;
	v_h = h;
	v_ang = ang;
	v_len = len;
}

void fragment() {
	float f = abs(dot(normalize(NORMAL), normalize(VIEW)));   // (1: its skin facing you; 0: its outline)
	// (its streaks: the noise stretched along it, going round - faster low down, where it's narrow)
	float a2 = v_ang + spin * game_time * turn * (0.9 + 1.6 * (1.0 - v_h));
	vec3 sp = vec3(cos(a2), v_len * 0.05, sin(a2));
	float n1 = texture(noise_tex, sp * vec3(0.9, 1.0, 0.9) + vec3(seed * 1.3)).r;
	float n2 = texture(noise_tex, sp * vec3(2.6, 3.2, 2.6) + vec3(0.37 + seed)).r;
	float dens = mix(0.5, n1 * 0.62 + n2 * 0.38, streaks);
	vec3 base = tint.rgb;
	float alpha;
	if (v_shell < 0.5) {          // (the funnel's body)
		alpha = smoothstep(0.0, edge, f) * clamp(density * (0.72 + 0.7 * dens), 0.0, 1.0);
		alpha *= 1.0 - smoothstep(0.9, 1.0, v_h);   // (into the cloud it hangs from)
		alpha *= smoothstep(0.0, 0.012, v_h);
	} else if (v_shell < 1.5) {   // (the haze round it)
		alpha = pow(f, 1.6) * haze_k * smoothstep(0.3, 0.72, dens) * (1.0 - smoothstep(0.82, 1.0, v_h)) * smoothstep(0.0, 0.03, v_h);
		base = mix(tint.rgb, dust.rgb, 0.35 * (1.0 - v_h));
	} else {                      // (the dust at its foot)
		float up = clamp(v_len / 3.6, 0.0, 1.0);
		alpha = pow(f, 1.2) * skirt_k * smoothstep(0.28, 0.7, dens + 0.15 * (1.0 - up)) * pow(1.0 - up, 1.3);
		base = dust.rgb;
	}
	vec3 light = ambient.rgb + sun_col.rgb * (0.22 + 0.78 * clamp(0.5 + 0.5 * v_lit, 0.0, 1.0));
	vec3 col = base * light * (0.62 + 0.76 * dens);
	// (a fire whirl: the fire inside it showing through its streaks, brightest low down)
	col += glow.rgb * glow_k * pow(clamp(dens * 1.5 - 0.25, 0.0, 1.0), 2.2) * mix(1.0, 0.25, v_h) * (v_shell < 1.5 ? 1.0 : 0.6);
	float dist = length(VERTEX);
	col = mix(col, air.rgb * (ambient.rgb + sun_col.rgb * 0.6), 1.0 - exp(-dist * air.a));
	ALBEDO = col;
	ALPHA = clamp(alpha, 0.0, 1.0) * smoothstep(0.0, 0.06, k);
}
