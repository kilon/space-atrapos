// A cave lake's surface (CaveLook.water_material): still black water mirroring your lamp, rings where drops fall
// (mode 0); lava's slow crust, glowing through its cracks (1); ice, clear and cold (2). Its edge under the rock (the bowl).
shader_type spatial;
render_mode cull_disabled;
#ifndef GAME_TIME_DECL
#define GAME_TIME_DECL
global uniform float game_time;   // (the world's clock: stops while the game is paused - TIME never does; scripts/core/game_clock.gd)
#endif

uniform int mode = 0;
uniform sampler3D noise_tex : filter_linear_mipmap, repeat_enable;

varying vec3 v_p;

void vertex() {
	v_p = VERTEX;
}

float nz(vec3 p) {
	return texture(noise_tex, p).r;
}

void fragment() {
	vec2 q = v_p.xz;
	if (mode == 1) {
		float crust = nz(vec3(q * 0.09, game_time * 0.004));
		float web = pow(1.0 - abs(nz(vec3(q * 0.23, 0.3 + game_time * 0.006)) * 2.0 - 1.0), 9.0);
		ALBEDO = vec3(0.05, 0.04, 0.04) * (0.6 + crust);
		ROUGHNESS = 0.85;
		EMISSION = vec3(1.0, 0.33, 0.06) * (web * 2.6 + 0.15 * smoothstep(0.55, 0.8, crust)) * (0.8 + 0.2 * sin(game_time * 0.6 + crust * 12.0));
	} else if (mode == 2) {
		float cr = pow(1.0 - abs(nz(vec3(q * 0.17, 0.7)) * 2.0 - 1.0), 12.0);
		ALBEDO = mix(vec3(0.05, 0.16, 0.24), vec3(0.75, 0.88, 0.95), cr * 0.7 + 0.1);
		ROUGHNESS = 0.06 + cr * 0.4;
		SPECULAR = 0.6;
	} else {
		// (drops falling into it: rings spreading from points that come and go)
		vec2 cell = floor(q * 0.5);
		vec2 h = fract(sin(vec2(dot(cell, vec2(127.1, 311.7)), dot(cell, vec2(269.5, 183.3)))) * 43758.5453);
		float t = fract(game_time * 0.21 + h.x);
		float d = length(fract(q * 0.5) - (0.25 + 0.5 * h)) * 2.0;
		float ring = sin((d - t * 1.6) * 40.0) * exp(-d * 3.0) * (1.0 - t) * step(d, t * 1.6 + 0.05);
		vec3 n = normalize(vec3(ring * 0.25 + (nz(vec3(q * 0.4, game_time * 0.03)) - 0.5) * 0.06, 1.0, (nz(vec3(q * 0.4 + 7.0, game_time * 0.03)) - 0.5) * 0.06));
		NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(n, 0.0)).xyz);
		ALBEDO = vec3(0.012, 0.02, 0.022);
		ROUGHNESS = 0.03;
		SPECULAR = 0.7;
		METALLIC = 0.0;
	}
}
