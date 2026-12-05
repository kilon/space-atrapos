// The mushroom mammoth's skin and fungus (CosmosMammoth), physically based. Its hide: thick skin cracked into
// plates, the plates into cells, the cells pored - three scales of one smooth noise worked out here (no texture's
// grain when it towers over you), each fading as it grows too fine to see - folded at the joints and ringed along
// the trunk, bumped from each vertex's rest place (CUSTOM0: the detail rides with the bones); broad tone, sparse
// coarse hair, the thin ears pink and lit through. Clean: no mud, no dust (`mud`, `dust` - 0 as the game has it).
// Ivory tusks with their growth lines, stained at the root, polished at the tip; horn toenails; eyes - a brown
// iris, a round pupil, wet. The fungus: a moist cap (c2) darker at its crown and grooved at its rim, round
// raised warts, pale gills under it (the light through the cap on them), a fibrous stalk. COLOR: r 0..0.2 fungus,
// 0.4 a nail, 0.6 a tusk, 0.8 an eye; g a fold's strength / the fungus's part (0 stalk, 0.5 gills, 1 cap) / along
// a tusk / an eye's depth; b thin and pink; a hair (a small mushroom's cap: its warts' fineness). A flash when hit.
shader_type spatial;
render_mode diffuse_burley, cull_back;

uniform vec4 c1 : source_color = vec4(0.45, 0.4, 0.38, 1.0);
uniform vec4 c2 : source_color = vec4(0.75, 0.2, 0.15, 1.0);
uniform float flash = 0.0;
uniform float mud = 0.0;       // (mud up its legs: none - a clean animal)
uniform float dust = 0.0;      // (dust over its back: none)
uniform sampler3D noise_tex : filter_linear, repeat_enable;

varying vec3 rest;

void vertex() {
	rest = CUSTOM0.xyz;
}

float nz(vec3 p) {
	return texture(noise_tex, p).r;
}

float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

vec2 hash22(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.xx + q.yz) * q.zy);
}

// A smooth noise worked out here (0..1): no texels to show however near.
float vnoise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	vec3 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	float a = mix(mix(mix(hash13(i), hash13(i + vec3(1, 0, 0)), u.x), mix(hash13(i + vec3(0, 1, 0)), hash13(i + vec3(1, 1, 0)), u.x), u.y),
		mix(mix(hash13(i + vec3(0, 0, 1)), hash13(i + vec3(1, 0, 1)), u.x), mix(hash13(i + vec3(0, 1, 1)), hash13(i + vec3(1, 1, 1)), u.x), u.y), u.z);
	return a;
}

// A crack network: thin lines where a noise crosses its middle (1 on a crack).
float cracks(float n, float sharp) {
	return pow(1.0 - abs(n * 2.0 - 1.0), sharp);
}

// Round warts scattered over a cap: each one's dome (0 between them .. 1 at its top).
float warts(vec2 x) {
	vec2 i = floor(x);
	vec2 f = fract(x);
	float m = 0.0;
	for (int yy = -1; yy <= 1; yy++) {
		for (int xx = -1; xx <= 1; xx++) {
			vec2 o = vec2(float(xx), float(yy));
			vec2 hs = hash22(i + o);
			float r = 0.12 + 0.22 * fract(hs.x * 7.13 + hs.y * 3.7);
			float d = length(o + 0.2 + 0.6 * hs - f) / r;
			m = max(m, sqrt(max(1.0 - d * d, 0.0)));
		}
	}
	return m;
}

void fragment() {
	vec3 p = rest;
	float kind = COLOR.r;
	float fung = kind < 0.3 ? clamp(kind / 0.2, 0.0, 1.0) : 0.0;
	float g = COLOR.g;
	// How fine a detail still reads here (fading what would shimmer far off).
	float px = length(fwidth(p));
	float fine = 1.0 - smoothstep(0.0007, 0.002, px);
	float mid = 1.0 - smoothstep(0.002, 0.006, px);
	float far = 1.0 - smoothstep(0.004, 0.013, px);
	float n_big = nz(p * 1.7 + vec3(0.3));
	float n_mid = nz(p * 5.3 + vec3(0.11, 0.7, 0.2));
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	// --- The skin: plates, cells, pores; folds at the joints ---
	// (each scale two noises turned against one another and bent by the broad tone: no grid in the cracks)
	vec3 q = p * vec3(1.0, 1.5, 1.0) + (vec3(n_mid, n_big, nz(p * 4.1 + vec3(0.6))) - 0.5) * 0.05;   // (its creases lying across the hang of the skin)
	vec3 qr = vec3(q.x * 0.62 + q.z * 0.52 - q.y * 0.58, q.x * 0.48 + q.y * 0.8 + q.z * 0.36, q.z * 0.78 - q.x * 0.62 + q.y * 0.1);
	float thin = 1.0 - COLOR.b * 0.85;   // (the ears, the lip: smooth skin)
	float a1 = 0.5 * (vnoise(q * 31.0) + vnoise(qr * 43.0 + vec3(2.7, 8.1, 5.3)));
	float plates = cracks(a1, 9.0) * far * thin;
	float cells = 0.0;
	float pores = 0.0;
	if (mid > 0.0) {
		cells = cracks(0.5 * (vnoise(q * 97.0 + vec3(7.3, 1.1, 4.7)) + vnoise(qr * 131.0 + vec3(1.9, 6.4, 3.3))), 6.0) * mid * thin;
	}
	if (fine > 0.0) {
		pores = cracks(vnoise(q * 290.0 + vec3(3.1, 9.2, 5.5)), 3.0) * fine;
	}
	float fold = sin(UV.y * 95.0 + a1 * 6.0 + UV.x * 1.5) * 0.5 + 0.5;
	fold = pow(fold, 3.0) * g * far;
	float hn = mid > 0.0 ? vnoise(vec3(p.x * 240.0, p.y * 26.0, p.z * 240.0)) : 0.0;
	float hairs = smoothstep(0.8 - COLOR.a * 0.1, 0.88 - COLOR.a * 0.06, hn) * mid * smoothstep(0.2, 0.7, COLOR.a);
	float h = -plates * 0.9 - cells * 0.45 - pores * 0.18 - fold * 0.9 + hairs * 0.25;
	vec3 skin = c1.rgb * (0.76 + 0.4 * n_big) * (0.93 + 0.14 * n_mid);
	skin *= 1.0 - plates * 0.24 - cells * 0.12 - pores * 0.06 - fold * 0.22;
	skin = mix(skin, c1.rgb * vec3(1.2, 0.84, 0.78) * 0.98, COLOR.b * 0.6);            // (pink: the ears' insides, the trunk's tip, the lip)
	skin = mix(skin, c1.rgb * vec3(0.42, 0.33, 0.26) + vec3(0.03, 0.02, 0.01), hairs * 0.85);   // (coarse brown hairs)
	float low = 0.0;
	if (mud > 0.0 || dust > 0.0) {
		low = smoothstep(0.62, 0.08, p.y + (n_mid - 0.5) * 0.3) * mud;
		float dusted = smoothstep(1.35, 1.6, p.y + (n_big - 0.5) * 0.3) * 0.22 * (1.0 - fung) * dust;
		skin = mix(skin, vec3(0.6, 0.54, 0.45) * (0.85 + 0.3 * n_mid), dusted);
		skin = mix(skin, vec3(0.26, 0.2, 0.14) * (0.8 + 0.4 * n_mid), low * 0.85);
	}
	float rough = mix(0.8, 0.95, max(low, max(plates, cells * 0.6))) - COLOR.b * 0.25;
	float spec = 0.32;
	float coat = 0.0;
	float bump = 0.019;
	vec3 albedo = skin;
	vec3 back = vec3(0.6, 0.2, 0.13) * COLOR.b * 0.6;   // (the sun through an ear)
	// --- The fungus ---
	if (fung > 0.0) {
		vec3 cream = vec3(0.92, 0.88, 0.78);
		vec3 f;
		float fh;
		float fr;
		if (g > 0.75) {   // (the cap: moist, darker at its crown, grooved at its rim; round raised warts)
			vec2 d = UV.y * vec2(cos(UV.x * 6.2832), sin(UV.x * 6.2832));
			float scale = mix(17.0, 70.0, COLOR.a);
			float w = warts(d * scale + (n_mid - 0.5) * 0.1) * smoothstep(0.0, 0.03, UV.y * scale / 17.0);
			float wart = smoothstep(0.05, 0.3, w);
			float rim = smoothstep(0.55, 0.78, UV.y) * (1.0 - COLOR.a);
			float groove = (sin(UV.x * 6.2832 * 96.0) * 0.5 + 0.5) * rim * far;
			vec3 red = c2.rgb * mix(0.72, 1.0, smoothstep(0.0, 0.4, UV.y)) * (0.86 + 0.26 * n_mid);
			red = mix(red, red * vec3(1.12, 0.82, 0.6) + vec3(0.03, 0.015, 0.0), rim * 0.55);   // (paler, more orange at the margin)
			red *= 1.0 - groove * 0.14;
			f = mix(red, cream * (0.86 + 0.14 * w) * (0.9 + 0.15 * n_mid), wart);
			fh = w * 0.9 - groove * 0.12;
			fr = mix(0.26, 0.78, wart);
			coat = (1.0 - wart) * 0.55;
			back += c2.rgb * 0.22;
		} else if (g > 0.25) {   // (the gills: thin pale plates radiating to the rim, the cap's colour lit through them)
			float gill = abs(sin(UV.x * 3.14159 * 112.0));
			f = mix(cream * 0.5 + c2.rgb * 0.16, cream * 0.96, pow(gill, 0.7)) * (0.88 + 0.16 * n_mid);
			fh = gill * mid;
			fr = 0.78;
			back += (cream * 0.25 + c2.rgb * 0.35);
		} else {   // (the stalk: fibrous)
			float fib = vnoise(vec3(p.x * 150.0, p.y * 9.0, p.z * 150.0));
			float fib2 = nz(vec3(p.x * 9.0, p.y * 0.7, p.z * 9.0));
			f = cream * vec3(0.84, 0.8, 0.72) * (0.84 + 0.12 * fib * mid + 0.14 * fib2);
			f = mix(f, f * mix(vec3(0.8, 0.72, 0.62), vec3(1.0), smoothstep(1.42, 1.62, p.y)), 0.7);   // (shaded where it leaves the back)
			f = mix(f, c2.rgb * 0.7 + vec3(0.2, 0.15, 0.1), 0.06 + g * 1.2);
			fh = fib * 0.5 * mid;
			fr = 0.7;
			back += cream * 0.12;
		}
		albedo = mix(skin, f, fung);
		h = mix(h, fh, fung);
		rough = mix(rough, fr, fung);
		spec = mix(spec, 0.45, fung);
		coat *= fung;
	}
	// --- A toenail, a tusk, an eye ---
	if (kind > 0.3 && kind < 0.5) {
		float grain = vnoise(vec3(p.x * 60.0, p.y * 400.0, p.z * 60.0));
		albedo = vec3(0.62, 0.57, 0.48) * (0.82 + 0.2 * n_mid) * (0.94 + 0.1 * grain * mid);
		albedo = mix(albedo, vec3(0.26, 0.2, 0.14), low * 0.6);
		h = grain * 0.3 * mid;
		rough = 0.5;
		spec = 0.45;
		back = vec3(0.0);
	} else if (kind > 0.5 && kind < 0.7) {
		float lines = sin(UV.y * 140.0 + n_mid * 3.0) * 0.5 + 0.5;
		float crack = cracks(vnoise(vec3(p.x * 30.0, p.y * 30.0, p.z * 240.0) + UV.x * 14.0), 9.0) * mid * (1.0 - g);
		albedo = vec3(0.78, 0.71, 0.56) * (0.9 + 0.14 * n_mid) * (0.95 + lines * 0.07);
		albedo = mix(albedo, vec3(0.5, 0.38, 0.25), (1.0 - smoothstep(0.0, 0.35, g)) * 0.65);   // (stained at the root)
		albedo = mix(albedo, vec3(0.95, 0.92, 0.84), smoothstep(0.8, 1.0, g) * 0.55);          // (the worn tip, polished)
		albedo *= 1.0 - crack * 0.3;
		h = lines * 0.25 * mid - crack * 0.5;
		rough = mix(0.42, 0.2, g);
		spec = 0.5;
		coat = 0.3 + 0.4 * g;
		back = vec3(0.08, 0.06, 0.04);
	} else if (kind > 0.7) {
		// (an eye - g: 0 its back .. 1 its front, looking out: the brown iris paler round the pupil, wet)
		float sn = sin(3.14159 * clamp(g, 0.0, 1.0));
		float front = smoothstep(0.5, 0.58, g);
		float iris = (1.0 - smoothstep(0.78, 0.9, sn)) * front;
		vec3 ic = mix(vec3(0.5, 0.3, 0.1), vec3(0.2, 0.1, 0.03), smoothstep(0.3, 0.8, sn)) * (0.8 + 0.4 * nz(vec3(UV.x * 7.0, 0.2, 0.6)));
		albedo = mix(vec3(0.03, 0.022, 0.018), ic, iris);
		albedo = mix(albedo, vec3(0.004), (1.0 - smoothstep(0.3, 0.4, sn)) * front);
		h = 0.0;
		rough = 0.05;
		spec = 0.8;
		coat = 0.7;
		back = vec3(0.0);
	}
	// The bump: the height's slope across the screen tilts the normal.
	vec3 dpdx = dFdx(VERTEX);
	vec3 dpdy = dFdy(VERTEX);
	float dhx = dFdx(h) * bump;
	float dhy = dFdy(h) * bump;
	vec3 r1 = cross(dpdy, NORMAL);
	vec3 r2 = cross(NORMAL, dpdx);
	float det = dot(dpdx, r1);
	vec3 grad = sign(det) * (dhx * r1 + dhy * r2);
	NORMAL = normalize(abs(det) * NORMAL - grad);
	ALBEDO = albedo;
	ROUGHNESS = rough;
	SPECULAR = spec;
	CLEARCOAT = coat;
	CLEARCOAT_ROUGHNESS = 0.12;
	BACKLIGHT = back;
	EMISSION = vec3(1.0, 0.25, 0.15) * flash;
}
