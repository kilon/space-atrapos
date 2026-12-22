// The deep sky's great things (sky.gdshader, its half-size pass - 2026-12-22): one to a system, tens of degrees wide -
// a supernova's remnant, a planetary nebula, a stars' nursery or a spiral galaxy (external/images/nebula_refs) - from
// the shared 3D noise: webs of filaments, shells, dust lanes. `uv`: across it, its half-width 1.

float nb(vec3 p) { return textureLod(noise_tex, p, 0.0).r; }

float nb_fbm(vec3 p) {
	return nb(p) * 0.5 + nb(p * 2.7 + 0.31) * 0.27 + nb(p * 7.1 + 0.57) * 0.15 + nb(p * 19.0 + 0.13) * 0.08;
}

// Threads: bright where the noise crosses its middle.
float nb_web(vec3 p, float sharp) {
	float a = 1.0 - abs(nb(p) * 2.0 - 1.0) * 1.6;
	float b = 1.0 - abs(nb(p * 2.6 + 0.4) * 2.0 - 1.0) * 1.6;
	float c = 1.0 - abs(nb(p * 6.7 + 0.8) * 2.0 - 1.0) * 1.6;
	return pow(clamp(a, 0.0, 1.0), sharp) * 0.5 + pow(clamp(b, 0.0, 1.0), sharp) * 0.32 + pow(clamp(c, 0.0, 1.0), sharp) * 0.18;
}

// rgb: its light; a: how much its dust hides of what's behind.
vec4 great_nebula(vec2 uv, int kind, float sd, vec3 ca, vec3 cb) {
	vec3 s = vec3(sd * 0.137, sd * 0.071, sd * 0.043);
	vec3 p = vec3(uv * 0.42, 0.0) + s;
	vec2 w = vec2(nb(p * 1.3), nb(p * 1.3 + 0.5)) - 0.5;
	vec3 col = vec3(0.0);
	float dust = 0.0;
	if (kind == 0) {            // a remnant: a burst cloud, blue within, gold and red threads out to its torn rim
		vec2 q = uv * vec2(0.85, 1.35) + w * 0.5;
		float r = length(q);
		float in_k = 1.0 - smoothstep(0.62, 0.98, r + (nb(p * 3.0) - 0.5) * 0.5);
		float web = nb_web(p * 1.7 + vec3(w * 0.3, 0.0), 7.0);
		float fine = nb_web(p * 5.0 + vec3(w * 0.5, 0.3), 6.0);
		vec3 rim = mix(vec3(0.2, 0.75, 0.6), vec3(1.0, 0.62, 0.18), smoothstep(0.25, 0.55, r));
		rim = mix(rim, vec3(1.0, 0.22, 0.05), smoothstep(0.55, 0.85, r));
		col = rim * (web * 1.5 + fine * 0.8) * in_k;
		col += mix(vec3(0.12, 0.35, 1.0), ca, 0.25) * exp(-r * r * 6.0) * (0.35 + 0.9 * nb_fbm(p * 2.0));
		col += vec3(0.75, 0.8, 1.0) * pow(web, 2.0) * exp(-r * r * 8.0) * 1.6;
	} else if (kind == 1) {     // a planetary nebula: shells in shells round a white spark, two plumes
		vec2 q = uv + w * 0.13;
		float r = length(q);
		float an = atan(q.y, q.x);
		float pet = 0.43 + 0.022 * abs(cos(an * 3.5 + sd)) + (nb(p * 2.5) - 0.5) * 0.05;
		float web = nb_web(p * 3.0, 5.0);
		float sh1 = exp(-pow((r - 0.17) / 0.022, 2.0)) * (0.4 + web) + 0.45 * smoothstep(0.19, 0.03, r);
		float sh2 = exp(-pow((r - pet) / (r > pet ? 0.022 : 0.075), 2.0));   // (a shell seen edge on: bright at its rim, falling off inwards)
		float r3 = length(q * vec2(0.9, 1.25));
		float sh3 = exp(-pow((r3 - 0.72) / (r3 > 0.72 ? 0.02 : 0.08), 2.0)) + 0.4 * exp(-pow((r3 - 0.93) / (r3 > 0.93 ? 0.025 : 0.1), 2.0));
		float rays = 0.6 + 0.8 * nb(vec3(cos(an), sin(an), 0.0) * 1.7 + s);
		col = vec3(0.2, 0.4, 1.0) * sh1 * 1.1;
		col += mix(vec3(0.75, 0.45, 1.0), vec3(1.0, 0.6, 0.35), web) * sh2 * (0.12 + web * 1.3) * 1.2;
		col += mix(vec3(0.1, 0.7, 0.8), ca, 0.3) * smoothstep(pet, 0.12, r) * (0.1 + web * 0.75 + nb_fbm(p * 2.0) * 0.25);
		col += mix(vec3(0.1, 0.75, 0.75), cb, 0.25) * (sh3 * (0.12 + web * 0.75) + smoothstep(0.98, 0.45, r3) * 0.07) * rays;
		vec2 j = vec2(abs(q.x), q.y);
		float jet = exp(-pow(j.y / max(0.23 * (1.05 - j.x), 0.015), 2.0)) * smoothstep(0.35, 0.6, j.x) * smoothstep(1.05, 0.85, j.x);
		col += vec3(1.0, 0.45, 0.14) * jet * (0.25 + web * 1.6);
		col += vec3(0.9, 0.9, 1.0) * exp(-r * 55.0) * 3.0;
	} else if (kind == 2) {     // a nursery: great clouds of rose, blue and amber round a white-hot heart, dark dust across
		vec3 q = p * vec3(0.8, 1.25, 1.0) + vec3(w * 0.22, 0.0);
		float edge = 1.0 - smoothstep(0.45, 1.0, length(uv * vec2(0.9, 1.15)) + (nb(p * 1.5) - 0.5) * 0.7);
		float n = nb_fbm(q * 1.6);
		float n2 = nb_fbm(q * 2.4 + 0.37);
		float n3 = nb_fbm(q * 1.1 + 0.71);
		float heart = exp(-dot(uv - vec2(-0.12, 0.08), uv - vec2(-0.12, 0.08)) * 13.0);
		float ridge = nb_web(q * 2.6 + vec3(0.0, 0.0, 0.2), 6.0);
		col = vec3(1.0, 0.22, 0.48) * smoothstep(0.38, 0.8, n) * 1.1;
		col += mix(vec3(0.15, 0.4, 0.75), ca, 0.35) * smoothstep(0.4, 0.8, n2) * 0.9;
		col += vec3(1.0, 0.5, 0.18) * smoothstep(0.5, 0.78, n3) * 0.75;
		col += vec3(1.0, 0.55, 0.5) * ridge * 0.3 * n;
		col = col * edge * (0.3 + 1.0 * exp(-dot(uv, uv) * 3.0)) + vec3(1.0, 0.86, 0.85) * heart * heart * (0.3 + n) * 1.3;
		dust = smoothstep(0.53, 0.68, nb_fbm(q * 1.35 + vec3(0.9, 0.2, 0.5))) * edge;
		col *= 1.0 - dust * 0.88;
	} else {                    // a galaxy: its gold heart, arms of blue stars and rose clouds, dust lanes between
		vec2 q = vec2(uv.x, uv.y * 3.1);
		float r = length(q);
		float an = atan(q.y, q.x);
		float tw = an - log(max(r, 0.03)) * 3.2 + (nb(vec3(q * 0.8, 0.2) + s) - 0.5) * 1.6;
		float arm = 0.5 + 0.5 * cos(tw * 2.0);
		float arm2 = 0.5 + 0.5 * cos(tw * 2.0 + 0.9);
		float disc = exp(-r * 2.9) * smoothstep(1.05, 0.7, r);
		vec3 k = vec3(q * 1.6, 0.0) + s;
		float grain = nb(k * 3.0) * 0.55 + nb(k * 9.0) * 0.45;
		float lane = smoothstep(0.55, 0.95, arm2) * smoothstep(0.35, 0.6, grain) * smoothstep(0.05, 0.2, r);
		vec3 ac = mix(vec3(1.0, 0.72, 0.42), vec3(0.42, 0.55, 1.0), smoothstep(0.08, 0.5, r));
		col = ac * disc * (0.35 + 2.4 * pow(arm, 2.0) * (0.4 + grain)) * 1.25;
		col += vec3(1.0, 0.3, 0.62) * pow(arm, 5.0) * smoothstep(0.6, 0.75, nb(k * 6.0 + 0.4)) * disc * 5.0;
		col *= 1.0 - lane * 0.75;
		col += vec3(1.0, 0.82, 0.55) * (exp(-r * r * 60.0) * 1.5 + exp(-length(uv * vec2(1.0, 1.7)) * 13.0) * 0.8);
	}
	return vec4(col, dust * 0.85);
}
