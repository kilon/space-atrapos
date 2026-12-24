shader_type spatial;
// The 3D game's characters (CosmosModels: a model's parts merged, their
// looks in the vertices): physically based - COLOR the albedo; CUSTOM0 =
// metallic, roughness, emission strength (glowing parts), recolour slot;
// CUSTOM1 = the vertex at rest (model space, m) - one draw.
// Clean, as new: every part exactly its own colour - nothing painted darker,
// no dirt, no wear, no baked shade (the light and the shadows are the scene's).
// Surfaces told apart by metallic and roughness: lacquered plates (a clear coat
// over the paint, smooth), polished metal, brushed alloy, rubber, woven cloth,
// bone - each with its own fine relief (a derivative bump: no tangents needed),
// laid out in the rest pose so it stays put on the parts as they move, and
// faded out with distance.
// Two lookups of the shared noise (Cosmos.noise_ready); without it, a cheap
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
uniform float relief = 1.0;         // (the fine relief's depth: 0 smooth)
uniform float gloss = 1.0;          // (the lacquer's clear coat: 0 none)

varying vec4 v_look;
varying vec3 v_rest;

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
	v_rest = CUSTOM1.xyz;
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
	vec3 vert_c = clamp(COLOR.rgb, vec3(0.0), vec3(1.0));   // (at a thin face's edge the anti-aliasing reads it past its ends - far over 1 or under 0: a flash in the glow)
	vec3 base = vert_c;
	float slot = floor(v_look.w + 0.5);
	float lum = dot(base, vec3(0.2126, 0.7152, 0.0722));
	vec4 rc = slot > 2.5 ? recolor_glow : (slot > 1.5 ? recolor_accent : (slot > 0.5 ? recolor_main : vec4(0.0)));
	float ref = slot > 2.5 ? 0.6 : (slot > 1.5 ? 0.17 : 0.78);   // (each slot's brightest part: its shades kept)
	base = mix(base, rc.rgb * clamp(lum / ref, 0.3, 1.3), rc.a);
	float metal = v_look.x;
	float rough = v_look.y;

	vec3 p = v_rest;
	float glow = step(0.01, v_look.z);
	float painted = 1.0 - smoothstep(0.25, 0.5, metal);        // (paint, lacquer, rubber, cloth: not bare metal)
	float soft = painted * smoothstep(0.56, 0.68, rough);      // (rubber, cloth, bone, hide)
	float coat = painted * (1.0 - soft);                       // (lacquered plates, enamel)
	float bare = 1.0 - painted;                                // (metal)
	float brushed = bare * smoothstep(0.29, 0.34, rough);      // (alloy, gunmetal: brushed - gold and bronze polished)
	float near = clamp(1.4 - length(fwidth(p)) * 60.0, 0.0, 1.0);   // (the fine detail faded out with distance: no shimmer)

	// the fine relief: a brushed metal's grain (long and thin, along the part), rubber's and bone's fine grain,
	// the weave of cloth, the faintest ripple in the lacquer
	float micro = nz(p * 61.0 + vec3(5.9, 2.3, 8.1));
	float grain = nz(vec3(p.x * 150.0 + p.z * 90.0, p.y * 9.0, p.z * 150.0 - p.x * 90.0) + vec3(1.3, 7.7, 0.4));
	float weave = sin(p.x * 700.0 + sin(p.y * 90.0) * 0.6) * sin(p.y * 700.0 + p.z * 700.0);
	float h = (micro - 0.5) * (0.00003 * coat + 0.0002 * soft + 0.00005 * bare)
		+ (grain - 0.5) * 0.00007 * brushed
		+ weave * 0.00025 * soft * smoothstep(0.66, 0.72, rough);
	NORMAL = bumped(NORMAL, VERTEX, h * relief * near * (1.0 - glow));

	ALBEDO = base;
	METALLIC = clamp(metal, 0.0, 1.0);
	ROUGHNESS = clamp(rough + (grain - 0.5) * 0.1 * brushed * near, 0.05, 1.0);
	// lacquer over the paint: a second, sharper highlight
	CLEARCOAT = coat * 0.7 * gloss * (1.0 - glow);
	CLEARCOAT_ROUGHNESS = 0.08;
	EMISSION = base * v_look.z;
}
