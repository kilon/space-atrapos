// A cave's rock (CaveLook.rock_material - the walls, floors and roofs of the caves' voxels, CosmosVoxels; its
// boulders too): by its kind - wet limestone in beds, with flowstone stains and a mud floor (karst); blue ice,
// seen into (ice); black basalt with glowing cracks (lava); dark rock veined with crystal (crystal); dry grey
// rock (dry). All from the planet-local position (the same rock wherever the world's turned to), a 3D noise.
// The sun's light only where the rock's open to the sky (UV.x: a mouth, a skylight's rim - deep in, none: the
// shadow maps don't reach that far). Glow-worms on a limestone roof.
shader_type spatial;
render_mode cull_back;
#ifndef GAME_TIME_DECL
#define GAME_TIME_DECL
global uniform float game_time;   // (the world's clock: stops while the game is paused - TIME never does; scripts/core/game_clock.gd)
#endif

#include "res://shaders/world/rock_tex.gdshaderinc"

uniform mat4 planet_inv;
uniform int stone = 1;               // what it is: a layer of the stones' pictures (rock_tex.gdshaderinc)
uniform sampler3D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float radius = 3000.0;
uniform vec4 rock_a : source_color = vec4(0.42, 0.38, 0.32, 1.0);   // the rock's two tones (its beds)
uniform vec4 rock_b : source_color = vec4(0.26, 0.23, 0.2, 1.0);
uniform vec4 floor_col : source_color = vec4(0.2, 0.16, 0.12, 1.0); // what lies on its floors (mud, grit, frost, ash)
uniform vec4 stain : source_color = vec4(0.5, 0.3, 0.14, 1.0);      // streaks down its walls (iron, soot, rime)
uniform float wet = 0.6;            // how wet it is: darker, shinier
uniform float rough = 0.9;          // its roughness, dry
uniform float beds = 1.0;           // how strongly it's bedded (limestone's layers)
uniform float ice = 0.0;            // 1: ice - seen into, blue
uniform float cracks = 0.0;         // 1: lava's glowing cracks
uniform vec4 crack_col : source_color = vec4(1.0, 0.32, 0.05, 1.0);
uniform float crystal = 0.0;        // 1: veins and specks of crystal
uniform vec4 crystal_col : source_color = vec4(0.5, 0.9, 1.0, 1.0);
uniform float worms = 0.0;          // 1: glow-worms on its roofs
uniform float drip = 0.0;           // 1: dripstone - smooth wet calcite, ringed, paler where it's growing
uniform float gem = 0.0;            // 1: a crystal - clear, lit from within
uniform float sky_k = -1.0;         // (>= 0: how open to the sky, whatever UV.x says - a boulder's, a preview's)

varying vec3 v_local;
varying vec3 v_nl;
varying float v_sky;

void vertex() {
	v_local = (planet_inv * (MODEL_MATRIX * vec4(VERTEX, 1.0))).xyz;
	v_nl = normalize(mat3(planet_inv) * (mat3(MODEL_MATRIX) * NORMAL));
	v_sky = sky_k >= 0.0 ? sky_k : UV.x;
}

float nz(vec3 p) {
	return texture(noise_tex, p).r;
}

void fragment() {
	vec3 p = v_local;
	vec3 up = normalize(p);
	vec3 nl = normalize(v_nl);
	float alt = length(p) - radius;
	float ny = dot(nl, up);
	float n_big = nz(p / 37.0);
	float n_mid = nz(p / 7.3 + 0.37);
	float n_fine = nz(p / 1.3 + 0.11);
	float n_grit = nz(p / 0.31 + 0.53);
	// Its relief: its stone's normal map laid on from three sides, once broad, once at its own size (the derivatives from
	// the view's place: the planet's are too far from its middle for a float's fine steps).
	mat3 VL = mat3(planet_inv) * mat3(INV_VIEW_MATRIX);
	vec3 dx = VL * dFdx(VERTEX), dy = VL * dFdy(VERTEX);
	vec3 w3 = pow(abs(nl), vec3(6.0));
	w3 /= w3.x + w3.y + w3.z + 1e-5;
	float near = 1.0 - smoothstep(0.012, 0.05, length(dx) + length(dy));
	float h1;
	float h2 = 0.5;
	vec4 T1 = rk_solid(p, dx, dy, w3, stone, stone, 2.3, h1);
	vec4 T2 = near > 0.0 ? rk_solid(p + 5.3, dx, dy, w3, stone, stone, 0.6, h2) : vec4(0.0, 0.0, 0.0, 0.5);
	// Beds: layers across the walls, a little tilted and wavy; ledges where they change.
	float bed_y = alt + (n_big - 0.5) * 9.0 + dot(p, vec3(0.031, 0.0, 0.017));
	float band = fract(bed_y / 2.3);
	float bed = smoothstep(0.0, 0.08, band) * (1.0 - smoothstep(0.8, 1.0, band));
	float bed_tone = nz(vec3(floor(bed_y / 2.3) * 0.37, 0.5, 0.5));
	vec3 col = mix(rock_b.rgb, rock_a.rgb, clamp(n_mid * 0.7 + bed_tone * 0.6 * beds + n_fine * 0.25 - 0.2, 0.0, 1.0));
	col *= mix(1.0, 0.72 + 0.28 * bed, beds * (1.0 - abs(ny)));
	// Streaks down the walls (what the water leaves); the floor's own cover; damp patches.
	float wall = 1.0 - smoothstep(0.35, 0.8, abs(ny));
	vec3 side = normalize(cross(up, vec3(0.31, 0.77, 0.55)));
	float streak = nz(vec3(dot(p, side) * 0.9, alt * 0.06, dot(p, cross(up, side)) * 0.9));
	col = mix(col, stain.rgb, wall * smoothstep(0.52, 0.8, streak) * 0.7);
	float flr = smoothstep(0.55, 0.9, ny);
	col = mix(col, floor_col.rgb * (0.75 + 0.5 * n_fine), flr * smoothstep(0.25, 0.6, n_mid + 0.25));
	float damp = wet * smoothstep(0.35, 0.7, n_big * 0.6 + n_mid * 0.5 + flr * 0.15);
	col *= 1.0 - 0.45 * damp;
	col *= (0.85 + 0.3 * n_grit) * mix(1.0, T1.w * 2.0, 1.0 - 0.5 * flr) * mix(1.0, T2.w * 2.0, 0.7 * near * (1.0 - 0.5 * flr));
	float r = mix(rough, 0.28, damp);
	vec3 glow = vec3(0.0);
	float bump = 1.0;
	if (ice > 0.0) {   // (seen into: what's in it - cracks, bubbles - further back the lower you look along it)
		vec3 vl = normalize(mat3(planet_inv) * (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
		vec3 in1 = p - vl * 0.9;
		vec3 in2 = p - vl * 2.4;
		float veins = pow(1.0 - abs(nz(in1 / 2.1) * 2.0 - 1.0), 30.0);
		float deepn = nz(in2 / 5.0 + 0.3);
		float fres = pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 3.0);
		vec3 icec = mix(vec3(0.03, 0.16, 0.3), vec3(0.3, 0.62, 0.8), deepn);
		icec = mix(icec, vec3(0.75, 0.9, 0.97), veins * 0.3 + fres * 0.3);
		icec = mix(icec, vec3(0.86, 0.92, 0.96), flr * smoothstep(0.3, 0.7, n_mid) * 0.8);   // (frost and snow on its floors)
		col = mix(col, icec, ice);
		r = mix(r, mix(0.07, 0.5, flr * smoothstep(0.3, 0.7, n_mid)), ice);
		glow += icec * 0.015 * ice;   // (the light that gets through it: never quite black)
		bump = mix(1.0, 0.35, ice);
	}
	if (cracks > 0.0) {
		// (the shared noise sits near its middle much of the time: its ridges drawn very thin, in a few patches only)
		float web = pow(1.0 - abs(nz(p / 2.9 + 0.2) * 2.0 - 1.0), 70.0) + pow(1.0 - abs(nz(p / 0.83 + 0.6) * 2.0 - 1.0), 90.0) * 0.5;
		float where = smoothstep(0.58, 0.7, nz(p / 19.0 + 0.71));
		float pulse = 0.75 + 0.25 * sin(game_time * 0.7 + n_big * 30.0);
		glow += crack_col.rgb * web * where * cracks * 3.0 * pulse;
		col *= 1.0 - 0.5 * where * cracks;
	}
	if (crystal > 0.0) {
		float vein = pow(1.0 - abs(nz(p / 4.1 + 0.4) * 2.0 - 1.0), 60.0) * smoothstep(0.56, 0.68, n_big);
		float spark = step(0.87, nz(p / 0.11)) * step(0.5, n_mid);
		col = mix(col, crystal_col.rgb, clamp(vein, 0.0, 1.0) * 0.7 * crystal);
		glow += crystal_col.rgb * (vein * 0.9 + spark * 0.25) * crystal;
		r = mix(r, 0.2, clamp(vein + spark, 0.0, 1.0) * crystal);
	}
	if (worms > 0.0 && ny < -0.15) {   // (glow-worms: points of blue light in patches of the roof)
		vec3 cell = floor(p * 1.6);
		vec3 h = fract(sin(vec3(dot(cell, vec3(127.1, 311.7, 74.7)), dot(cell, vec3(269.5, 183.3, 246.1)), dot(cell, vec3(113.5, 271.9, 124.6)))) * 43758.5453);
		float d = length(fract(p * 1.6) - (0.2 + 0.6 * h));
		float patch_k = smoothstep(0.56, 0.7, nz(p / 23.0 + 0.9));
		float twinkle = 0.7 + 0.3 * sin(game_time * (0.6 + h.x) + h.y * 40.0);
		glow += vec3(0.25, 0.9, 1.0) * (1.0 - smoothstep(0.03, 0.075, d)) * patch_k * worms * 2.2 * twinkle;
	}
	if (drip > 0.0) {   // (calcite: smooth, glistening, faint growth rings; the tips paler, still growing)
		float rings = 0.5 + 0.5 * sin(alt * 23.0 + n_mid * 6.0);
		col = mix(rock_b.rgb, rock_a.rgb, clamp(n_mid * 0.9 + 0.2 * rings, 0.0, 1.0)) * (0.85 + 0.25 * n_fine);
		col = mix(col, ice > 0.0 ? col : rock_a.rgb * 1.08, smoothstep(0.55, 0.85, n_fine) * 0.4);
		r = mix(r, 0.22, drip * 0.8 * clamp(wet + 0.3, 0.0, 1.0));
		bump *= 0.25;
		damp = max(damp, 0.6 * wet);
	}
	if (gem > 0.0) {
		float fr = pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 2.0);
		float inner = nz(p / 0.7 + 0.2);
		col = crystal_col.rgb * 0.25;
		glow = crystal_col.rgb * (0.45 + 0.9 * inner + 1.2 * fr) * gem;
		r = 0.08;
		bump = 0.0;
	}
	vec3 gl = (T1.xyz + T2.xyz * 0.7 * near) * bump * (1.0 - 0.45 * flr);   // (mud and grit lie in it on the floors)
	gl -= nl * dot(gl, nl);
	vec3 n2 = normalize(nl - gl);
	NORMAL = normalize(mat3(VIEW_MATRIX) * (transpose(mat3(planet_inv)) * n2));
	ALBEDO = col;
	ROUGHNESS = r;
	METALLIC = 0.0;
	SPECULAR = mix(0.3, 0.6, max(damp, ice));
	EMISSION = glow;
	AO = 0.62 + 0.18 * n_mid + 0.2 * smoothstep(0.1, 0.5, h1);
}

void light() {
	float k = LIGHT_IS_DIRECTIONAL ? v_sky : 1.0;
	float ndl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	DIFFUSE_LIGHT += ndl * ATTENUATION * LIGHT_COLOR / PI * k;
	vec3 h = normalize(VIEW + LIGHT);
	float ndh = clamp(dot(NORMAL, h), 0.0, 1.0);
	float a = max(ROUGHNESS * ROUGHNESS, 0.004);
	float d = a * a / (PI * pow(ndh * ndh * (a * a - 1.0) + 1.0, 2.0));
	SPECULAR_LIGHT += min(d, 40.0) * 0.045 * (1.0 - ROUGHNESS * 0.7) * ndl * ATTENUATION * LIGHT_COLOR / PI * k;
}
