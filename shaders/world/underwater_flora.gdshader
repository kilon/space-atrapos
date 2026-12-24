// The sea's plants and corals (CosmosUnderwater): vertex colours; kelp and
// sea grass bending with the current and swaying in the swell - more the
// higher up the plant (UV.y: the vertex's height, 0 at its foot, 1 at its
// tip; UV2.x the plant's height), by how supple that part is (UV.x: 1 a
// blade, 0 a coral's stone) - each plant in its own rhythm (its place).
shader_type spatial;
render_mode cull_disabled;
#ifndef GAME_TIME_DECL
#define GAME_TIME_DECL
global uniform float game_time;   // (the world's clock: stops while the game is paused - TIME never does; scripts/core/game_clock.gd)
#endif

global uniform float amb_flora_t;   // (the ambient motion clips - ambient_clips.gd: the sway's clock shift and size multiplier; 0 / 1 = as ever)
global uniform float amb_flora_amp;
uniform vec3 current = vec3(1.0, 0.0, 0.0);   // world: the flow's way and strength
uniform float swell = 1.0;
varying vec3 v_o;
varying flat float v_id;                      // (its own number: its colour's turn)
uniform vec3 glow_k = vec3(0.3);               // how bright what glows is (more in the dark; up by what the water takes on its way)
uniform vec3 fill = vec3(0.0);                // the water's own light, all round (scattered: the shade's not black)

float hash(vec3 p) {   // (whole numbers hashed as integers: the same whichever cell asks)
	uvec3 q = uvec3(ivec3(floor(p + 0.5)) + ivec3(32768)) * uvec3(1597334673u, 3812015801u, 2798796415u);
	uint n = (q.x ^ q.y ^ q.z) * 1597334673u;
	n ^= n >> 15u;
	n *= 2246822519u;
	n ^= n >> 13u;
	return float(n >> 8u) * (1.0 / 16777216.0);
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
	float flex = UV.x;
	float f = clamp(UV.y, 0.0, 1.0);
	float h = UV2.x;
	v_o = VERTEX;
	v_id = fract(sin(floor(length(MODEL_MATRIX[0].xyz) * 256.0 + 0.5) * 7.13) * 4373.5);
	if (UV2.y >= 4.9) {   // (a bubble: up the water from its vent, wandering, and round again)
		float k = fract(fract(UV2.y) + game_time * 0.11);
		VERTEX.y += k * h;
		VERTEX.xz += vec2(sin(game_time * 1.7 + UV2.y * 40.0), cos(game_time * 1.3 + UV2.y * 57.0)) * (0.04 + 0.3 * k);
	} else if (flex > 0.1) {
		float ph = fract(sin(floor(length(MODEL_MATRIX[0].xyz) * 64.0 + 0.5) * 1.433 + h * 13.1) * 43758.5) * 37.0;   // (its own phase - not from where it is: the world turns with its planet)
		mat3 m = mat3(MODEL_MATRIX);
		float s2 = max(dot(m[0], m[0]), 1e-4);
		vec3 cur = (transpose(m) * current) / s2;   // (the current in the plant's own space)
		cur.y = 0.0;
		float amp = flex * h * pow(f, 1.5) * 0.16 * amb_flora_amp;
		float gt = game_time + amb_flora_t;
		vec3 sway = cur * (0.7 + 0.3 * sin(gt * 0.45 + ph + f * 2.0))
			+ vec3(sin(gt * 0.8 + ph + f * 2.6), 0.0, cos(gt * 0.63 + ph * 1.3 + f * 2.1)) * 0.45 * swell;
		VERTEX += sway * amp;
		VERTEX.y -= dot(sway, sway) * amp * amp * 0.35 / max(h, 0.2);   // (a bent stalk is a little lower)
	}
}

void fragment() {
	// (0 .. 1: on a blade thinner than a pixel the anti-aliasing reads the colour past the blade's edge, over 1
	// or below 0 - pow() of that is not a number, and the glow spreads that one pixel into a flickering ball of light)
	vec3 col = clamp(COLOR.rgb, vec3(0.0), vec3(1.0));
	vec3 c = col;
	float ndv = clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	if (UV2.y >= 4.9) {   // (a bubble: a bright rim, a glint, clear in the middle)
		if (ndv > 0.72 && ndv < 0.93) {
			discard;
		}
		ALBEDO = vec3(0.7, 0.85, 0.9);
		ROUGHNESS = 0.05;
		SPECULAR = 0.9;
		EMISSION = (fill * 1.6 + vec3(0.05, 0.09, 0.1)) * c;
	} else {
	if (UV.x > 0.02 && UV.x < 0.1) {
		// (bare stone under the corals, a vent's chimney: knobbly, pitted, mottled - its relief from how its height changes
		// across the screen)
		float far = smoothstep(0.004, 0.03, length(fwidth(v_o)));
		float h1 = vnoise(v_o * 6.0) * 0.6 + vnoise(v_o * 15.0) * 0.4;
		float h2 = vnoise(v_o * 46.0);
		float hh = h1 + h2 * 0.25 * (1.0 - far);
		c *= c * 1.5;
		c *= (0.45 + 1.1 * h1) * mix(0.75 + 0.5 * h2, 1.0, far);
		vec3 dx = dFdx(VERTEX), dy = dFdy(VERTEX);
		vec3 r1 = cross(dy, NORMAL), r2 = cross(NORMAL, dx);
		float det = dot(dx, r1);
		vec3 g = sign(det) * (dFdx(hh) * r1 + dFdy(hh) * r2) * 0.09 * (1.0 - far * 0.7);
		NORMAL = normalize(max(abs(det), 1e-12) * NORMAL - g);
	} else if (UV.x < 0.3 && UV2.y < 0.05) {
		// (a coral, a sponge: each colony its own colour - the kind's turned round the wheel a way - and its polyps
		// in winding ridges)
		c = pow(c, vec3(1.5));   // (deep, full colours: the mesh's are paler as light than as paint)
		float a = (v_id - 0.5) * 2.6;
		vec3 k = vec3(0.57735);
		c = max(c * cos(a) + cross(k, c) * sin(a) + k * dot(k, c) * (1.0 - cos(a)), vec3(0.02));
		// (its polyps: winding ridges with a pale crest and a dark groove between, finer on some colonies than others)
		float far = smoothstep(0.003, 0.02, length(fwidth(v_o)));
		float m = abs(vnoise(v_o * mix(19.0, 34.0, fract(v_id * 7.7))) - 0.5) * 2.0;
		float ridge = smoothstep(0.02, 0.3, m) * (0.8 + 0.4 * vnoise(v_o * 90.0));
		c *= mix(0.42 + 0.85 * ridge, 1.0, far);
		vec3 dx = dFdx(VERTEX), dy = dFdy(VERTEX);
		vec3 r1 = cross(dy, NORMAL), r2 = cross(NORMAL, dx);
		float det = dot(dx, r1);
		NORMAL = normalize(max(abs(det), 1e-12) * NORMAL - sign(det) * (dFdx(ridge) * r1 + dFdy(ridge) * r2) * 0.007 * (1.0 - far));
		c *= 0.72 + 0.4 * clamp(UV.y, 0.0, 1.0);
		c *= 1.0 + 0.55 * pow(1.0 - ndv, 3.0);   // (soft flesh over the stone: pale at its edges)
	} else {
		c = pow(c, vec3(1.35)) * (0.75 + 0.5 * clamp(UV.y, 0.0, 1.0));   // (a blade: paler to its tip)
	}
	ALBEDO = c;
	ROUGHNESS = mix(0.55, 0.85, UV.x);
	SPECULAR = 0.35;
	BACKLIGHT = col * 0.35 * UV.x;   // (thin blades: lit through)
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
		ALBEDO *= 0.7;   // (a sponge's inside, a blade's underside)
	}
	EMISSION = ALBEDO * fill + col * col * UV2.y * glow_k * (0.8 + 0.2 * sin(game_time * 0.9 + v_id * 40.0));
	}
}
