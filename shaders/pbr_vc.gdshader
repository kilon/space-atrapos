shader_type spatial;
// The 3D game's characters (CosmosModels: a model's parts merged, their
// looks in the vertices): physically based - COLOR the albedo and, in its alpha,
// the baked occlusion (ModelShade: 1 open .. 0 shut in a gap); CUSTOM0 =
// metallic, roughness, emission strength (glowing parts), recolour slot + the
// baked smooth edge (its fraction: 0.5 flat, up to a ridge, down to a furrow);
// CUSTOM1 = the vertex at rest (model space, m) and its normal's up; CUSTOM2 =
// the distance (m) to each of its triangle's sharp edges (ModelShade: 100 none,
// below zero an inner corner's) - one draw.
// Surfaces: lacquered plates (a clear coat over the paint), bare and polished
// metal, rubber, woven cloth, bone - told apart by metallic and roughness - each
// with its own fine relief (a derivative bump: no tangents needed).
// Worn where things wear, from the rest pose (so it stays put on the parts as
// they move): paint chipped through to the metal along the edges that stick out
// (ragged, a few millimetres), metal polished there, a line of dirt along the
// inner corners, more in the gaps and up from the feet, dust on what faces up,
// a few fine scratches. Lit parts kept clean.
// Four lookups of the shared noise (Cosmos.noise_ready); without it, a cheap
// value noise stands in.
render_mode cull_back;
stencil_mode write, compare_always, 1;   // (marks where a character is: the scanned veins' hologram never drawn over one - vein_holo)

// Recolouring (the towns' people): the parts of slot 1 (armour), 2 (accent),
// 3 (glow) - CUSTOM0.w - take these colours (linear), as much as their alpha.
uniform vec4 recolor_main = vec4(0.0);
uniform vec4 recolor_accent = vec4(0.0);
uniform vec4 recolor_glow = vec4(0.0);

uniform sampler3D noise_tex : filter_linear, repeat_enable;
uniform float has_noise = 0.0;      // (1 once noise_tex is given)
uniform float weathering = 1.0;     // (0 factory new .. 1 in service)
uniform float relief = 1.0;         // (the fine relief's depth: 0 smooth)
uniform float chip_reach = 0.004;   // (m: how far in from a sharp edge the paint is chipped, on average)

varying vec4 v_look;
varying vec4 v_rest;
varying vec3 v_edge;

// `n` (view space) tilted by the slope of height `h` (m) across the surface at `p` (view space):
// a bump with no tangents - from the screen's own derivatives.
vec3 bumped(vec3 n, vec3 p, float h) {
	vec3 dpx = dFdx(p);
	vec3 dpy = dFdy(p);
	vec3 r1 = cross(dpy, n);
	vec3 r2 = cross(n, dpx);
	float det = dot(dpx, r1);
	vec3 g = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
	return normalize(abs(det) * n - g);
}

void vertex() {
	v_look = CUSTOM0;
	v_rest = CUSTOM1;
	v_edge = CUSTOM2.xyz;
	if (abs(v_edge.x) + abs(v_edge.y) + abs(v_edge.z) <= 0.0) {
		v_edge = vec3(100.0);   // (a mesh without them: no sharp edge near)
	}
}

float h3(vec3 p) {
	return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

// The shared noise (4 features a unit, about 0.5 +- 0.25), or a value noise like it.
float nz(vec3 p) {
	if (has_noise > 0.5) {
		return texture(noise_tex, p).r;
	}
	vec3 q = p * 4.0;
	vec3 i = floor(q);
	vec3 f = q - i;
	f = f * f * (3.0 - 2.0 * f);
	float a = mix(mix(h3(i), h3(i + vec3(1, 0, 0)), f.x), mix(h3(i + vec3(0, 1, 0)), h3(i + vec3(1, 1, 0)), f.x), f.y);
	float b = mix(mix(h3(i + vec3(0, 0, 1)), h3(i + vec3(1, 0, 1)), f.x), mix(h3(i + vec3(0, 1, 1)), h3(i + vec3(1, 1, 1)), f.x), f.y);
	return 0.5 + (mix(a, b, f.z) - 0.5) * 0.6;
}

void fragment() {
	vec3 base = COLOR.rgb;
	float ao = COLOR.a;
	float slot = floor(v_look.w + 0.001);
	float edge = clamp((v_look.w - slot) / 0.8, 0.0, 1.0);    // (smooth surfaces: 0.5 flat .. 1 a ridge; under 0.5 a furrow)
	// the nearest sharp edge that sticks out, and the nearest inner corner (m)
	vec3 eo = mix(vec3(100.0), v_edge, step(vec3(0.0), v_edge));
	vec3 ei = mix(vec3(100.0), -v_edge - 0.001, step(v_edge, vec3(-0.0005)));
	float d_out = min(eo.x, min(eo.y, eo.z));
	float d_in = min(ei.x, min(ei.y, ei.z));
	float lum = dot(base, vec3(0.2126, 0.7152, 0.0722));
	vec4 rc = slot > 2.5 ? recolor_glow : (slot > 1.5 ? recolor_accent : (slot > 0.5 ? recolor_main : vec4(0.0)));
	float ref = slot > 2.5 ? 0.6 : (slot > 1.5 ? 0.17 : 0.78);   // (each slot's brightest part: its shades kept)
	base = mix(base, rc.rgb * clamp(lum / ref, 0.3, 1.3), rc.a);
	vec3 lit = base;
	float metal = v_look.x;
	float rough = v_look.y;

	vec3 p = v_rest.xyz;
	float up = v_rest.w;
	float glow = step(0.01, v_look.z);
	float k = weathering * (1.0 - glow);                       // (lit parts: clean)
	float painted = 1.0 - smoothstep(0.25, 0.5, metal);        // (paint, lacquer, rubber, cloth: not bare metal)
	float soft = painted * smoothstep(0.56, 0.68, rough);      // (rubber, cloth, bone, hide: nothing to chip)
	float coat = painted * (1.0 - soft);                       // (lacquered plates)
	float near = clamp(1.4 - length(fwidth(p)) * 60.0, 0.0, 1.0);   // (the fine detail faded out with distance: no shimmer)

	float big = nz(p * 0.8 + vec3(3.1, 0.7, 5.3));
	float fine = nz(p * 13.0 + vec3(1.3, 7.7, 0.4));
	float micro = nz(p * 61.0 + vec3(5.9, 2.3, 8.1));
	// scratches: the high tops of a noise stretched thin (slanting), where the wear is
	vec3 sp = vec3(dot(p, vec3(0.8, 0.5, 0.33)) * 5.0, dot(p, vec3(-0.5, 0.8, 0.33)) * 60.0, p.z * 5.0);
	float sn = nz(sp + vec3(9.2, 2.1, 6.6));
	float scratch = smoothstep(0.76, 0.8, sn) * smoothstep(0.52, 0.68, big) * near * k * (1.0 - soft);

	// the gaps between plates, the creases: light kept out, dirt gathered
	float shut = 1.0 - ao;
	float crease = 1.0 - smoothstep(0.2, 0.42, edge);
	float seam = (1.0 - smoothstep(0.0, 0.004 + 0.014 * fine, d_in)) * near;   // (a line of dirt along an inner corner)
	float cavity = clamp(shut * 1.1 + crease * 0.35 + seam * 0.55, 0.0, 1.0);

	// grime: up from the feet in splashes, and in the gaps
	float low = 1.0 - smoothstep(0.04, 0.9, p.y);
	float splash = smoothstep(0.35, 0.72, big * 0.6 + fine * 0.4 + low * 0.3);
	float grime = low * low * (0.25 + 0.6 * splash) + cavity * (0.35 + 0.5 * fine) + (1.0 - smoothstep(-0.8, 0.1, up)) * 0.08;
	grime = clamp(grime, 0.0, 1.0) * k;
	base *= mix(vec3(1.0), vec3(0.36, 0.31, 0.26), grime * 0.85);
	rough = mix(rough, 0.9, grime * 0.5);
	metal *= 1.0 - grime * 0.3;

	// dust settled on what faces up
	float dust = smoothstep(0.45, 0.95, up) * (0.3 + 0.7 * big) * 0.12 * k;
	base = mix(base, vec3(0.34, 0.3, 0.25), dust);
	rough = mix(rough, 0.9, dust);

	// the edges that stick out: paint rubbed through to the metal (a dark rim of primer round it), metal polished
	// (a sharp edge: chipped as far in as the noise there reaches - nothing where it is low, chip_reach and more
	// where it is high, further near the feet; a smooth ridge: where its baked edge and the noise top a threshold)
	float wn = fine * 0.55 + micro * 0.25 + big * 0.2 + low * 0.04;
	float reach = chip_reach * max((wn - 0.53) * 8.0, 0.0);
	float chipped = (1.0 - smoothstep(reach * 0.75, reach + 0.0002, d_out)) * step(0.00001, reach);
	float primer = (1.0 - smoothstep(reach, reach * 1.35 + 0.0012, d_out)) * step(0.00001, reach);
	float ev = edge + (wn - 0.5) * 0.4;
	float worn = max(chipped, smoothstep(0.82, 0.87, ev)) * near * k * (1.0 - soft);
	float rim = max(max(primer, smoothstep(0.79, 0.82, ev)) * near * k * coat - worn, 0.0);
	base *= 1.0 - rim * 0.22;
	// (every sharp edge catches a little light: the paint thinner and rounder there)
	float lip = (1.0 - smoothstep(0.0, 0.0022, d_out)) * near * (1.0 - glow) * (1.0 - soft);
	base *= 1.0 + lip * 0.12;
	rough = mix(rough, rough * 0.8, lip);
	base = mix(base, mix(base * 1.3 + 0.03, vec3(0.44, 0.43, 0.41), coat), worn * mix(0.7, 0.9, coat));
	metal = mix(metal, 0.85, worn * coat);
	rough = mix(rough, mix(rough * 0.6, 0.4, coat), worn);

	// scratches: bare metal through paint, brighter on metal
	base = mix(base, mix(base * 1.15, vec3(0.3, 0.295, 0.285), coat), scratch * 0.5);
	metal = mix(metal, 0.8, scratch * coat * 0.6);
	rough = mix(rough, 0.42, scratch * 0.5);

	// a little unevenness in every surface, and darker where the light's kept out
	base *= 1.0 + ((fine - 0.5) * 0.07 + (big - 0.5) * 0.1) * k;
	base *= mix(0.8, 1.0, ao);
	rough = clamp(rough + (fine - 0.5) * 0.08 * k + (micro - 0.5) * 0.06 * near, 0.05, 1.0);

	// the fine relief: cast metal's grain, the weave of cloth, the paint's thickness where it's worn through
	float weave = sin(p.x * 700.0 + sin(p.y * 90.0) * 0.6) * sin(p.y * 700.0 + p.z * 700.0);
	float h = (micro - 0.5) * mix(0.00035, 0.00012, coat) + (fine - 0.5) * 0.0004 * (1.0 - coat)
		+ weave * 0.00025 * soft * smoothstep(0.66, 0.72, rough)
		- worn * coat * 0.0004 - scratch * 0.0002;
	NORMAL = bumped(NORMAL, VERTEX, h * relief * near * (1.0 - glow));

	ALBEDO = base;
	METALLIC = clamp(metal, 0.0, 1.0);
	ROUGHNESS = rough;
	// lacquer over the paint: a second, sharper highlight - gone where it's worn or dirty
	CLEARCOAT = coat * (1.0 - worn) * (1.0 - grime) * 0.6 * (1.0 - glow);
	CLEARCOAT_ROUGHNESS = 0.12 + grime * 0.4;
	AO = mix(1.0, ao, 0.85);
	AO_LIGHT_AFFECT = 0.35;
	EMISSION = lit * v_look.z * (0.9 + 0.2 * fine);
}
