// A planet's animal (CosmosCreature - CreatureLook's kit): physically based, lit as the world is. Its coat in the
// species' two colours and markings (pattern: 0 plain, 1 stripes, 2 spots - laid over the whole animal where it
// rests, CUSTOM0, so they stay put as it moves), paler under it, dusty down its legs, moss on its back; what the
// coat is (coat: 0 fur, 1 wool, 2 scales, 3 chitin, 4 hide, 5 feathers, 6 jelly, 7 rock with lit cracks) drawn in
// its colour, its roughness and its relief - fine detail fading with distance; a soft rim of light on fur, light
// through ears and wings. COLOR g: what each piece is (0 the coat, 1 horn, 2 claw or beak, 3 bare skin, 4 an eye -
// iris, pupil, a wet glint, 5 a wing's membrane, 6 shell plates, 7 a mushroom's cap, 8 glowing, 9 a plume in the
// accent colour, 10 flight feathers, 11 a pack, 12 an ear); r: a pale or inner side; a: a hard end (hoof, nose).
// A flash when it's hit.
shader_type spatial;
render_mode diffuse_lambert_wrap;

uniform vec4 c1 : source_color = vec4(0.5, 0.4, 0.3, 1.0);
uniform vec4 c2 : source_color = vec4(0.8, 0.7, 0.5, 1.0);
uniform vec4 c3 : source_color = vec4(0.8, 0.7, 0.5, 1.0);     // (its accent: plumes, quills, glowing caps, its ornaments)
uniform vec4 bare : source_color = vec4(0.12, 0.1, 0.09, 1.0);  // (bare skin: a bird's shanks and beak)
uniform int pattern = 0;
uniform int coat = 0;
uniform float flash = 0.0;
uniform float glow = 0.0;        // (glowing species: their second colour lit)
uniform vec4 eye : source_color = vec4(0.45, 0.3, 0.1, 1.0);
uniform float eye_glow = 0.0;
uniform int pupil = 0;           // (0 round, 1 a bar across - a goat's, 2 a slit, 3 none - an insect's)
uniform float moss = 0.0;
uniform float ornament = 0.0;    // (ringed marks on its shoulders and haunches)
uniform float eyespot = 0.0;     // (eye-spots at its flight feathers' ends)
uniform vec4 orn = vec4(-0.4, 0.4, 1.0, 0.25);   // (... their z, front and back, their height, their radius - units)
uniform float unit = 1.0;        // (metres a unit: its size)
uniform float tall = 1.5;        // (its height, units)
uniform float dusty = 1.0;
uniform float slither = 0.0;     // (a serpent's body waving)
uniform sampler3D noise_tex : filter_linear, repeat_enable;

varying vec3 ru;   // (where it rests in the animal, units)
varying vec3 rn;

void vertex() {
	ru = CUSTOM0.xyz;
	rn = NORMAL;
	if (slither > 0.0) {
		VERTEX.x += sin(ru.z * 5.0 - TIME * 2.6) * slither * smoothstep(-1.2, 0.2, ru.z);
	}
}

// Rows of round-ended scales lapping down the flow (+y): 1 at each one's middle, 0 at its edge.
float scales(vec2 p) {
	vec2 a = vec2(fract(p.x) - 0.5, fract(p.y) - 0.5);
	vec2 b = vec2(fract(p.x + 0.5) - 0.5, fract(p.y + 0.5) - 0.5);
	float ha = (1.0 - length(a) / 0.66) * (0.7 + 0.6 * (a.y + 0.5));
	float hb = (1.0 - length(b) / 0.66) * (0.7 + 0.6 * (b.y + 0.5));
	return clamp(max(ha, hb), 0.0, 1.0);
}

// The normal `nrm` tilted by the relief `h` (`amt` metres high) - from how h changes across the screen.
vec3 relief(vec3 nrm, vec3 pos, float h, float amt) {
	vec3 dpx = dFdx(pos);
	vec3 dpy = dFdy(pos);
	vec3 r1 = cross(dpy, nrm);
	vec3 r2 = cross(nrm, dpx);
	float det = dot(dpx, r1);
	vec3 g = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2) * amt;
	return normalize(abs(det) * nrm - g);
}

void fragment() {
	int kind = int(floor(COLOR.g * 16.0 + 0.5));
	vec3 n = normalize(rn);
	vec3 rm = ru * unit;
	// Along the coat: back and down over the surface (st: across the hairs, along them - metres).
	vec3 flow = normalize(vec3(0.0, -0.45, 1.0));
	vec3 d = normalize(flow - n * dot(flow, n) + vec3(0.0, -0.001, 0.001));
	vec3 e = cross(n, d);
	vec2 st = vec2(dot(rm, e), dot(rm, d));
	float px = length(fwidth(rm));
	float fine = 1.0 - smoothstep(0.004, 0.022, px);
	float mid = 1.0 - smoothstep(0.02, 0.14, px);
	float n1 = texture(noise_tex, ru * 0.9 + 0.17).r;
	float n2 = texture(noise_tex, ru * 2.7 + 0.31).r;
	float strand = texture(noise_tex, vec3(st.x * 120.0, st.y * 9.0, 0.37)).r;
	float clump = texture(noise_tex, vec3(st.x * 22.0, st.y * 3.0, 0.71)).r;
	float grain = texture(noise_tex, rm * 11.0).r;
	float under = smoothstep(0.1, 0.85, -n.y);
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fres = pow(1.0 - ndv, 3.0);

	// Its markings.
	float k = 0.0;
	float ring = 0.0;
	if (pattern == 1) {
		float s = ru.z * 24.0 + ru.y * 7.0 + (n1 - 0.5) * 5.0;
		k = smoothstep(0.56, 0.72, sin(s) * 0.5 + 0.5) * (1.0 - under * 0.85);
	} else if (pattern == 2) {
		k = smoothstep(0.6, 0.635, n2) * (1.0 - under * 0.85);
		ring = (smoothstep(0.555, 0.59, n2) - smoothstep(0.6, 0.635, n2)) * (1.0 - under);
	}
	vec3 belly = pattern == 0 ? c2.rgb : mix(c1.rgb, vec3(0.9, 0.86, 0.78), 0.55);
	vec3 base = mix(c1.rgb, c2.rgb, k);
	base = mix(base, c1.rgb * 0.45, ring * 0.7);
	base = mix(base, belly, under * 0.75 * (1.0 - k));
	base = mix(base, c2.rgb, COLOR.r * (kind == 0 ? 0.85 : 0.0));   // (a pale tip)
	base *= 0.8 + 0.4 * n1;
	// The ringed marks: on its shoulder and its haunch, each side.
	if (ornament > 0.0 && kind == 0) {
		float d1 = length(vec2(ru.z - orn.x, ru.y - orn.z));
		float d2 = length(vec2(ru.z - orn.y, ru.y - orn.z));
		float dd = min(d1, d2) / orn.w;
		float rings = smoothstep(0.5, 0.9, sin(dd * 9.4 - 1.2)) * (1.0 - smoothstep(0.85, 1.0, dd)) * smoothstep(0.35, 0.8, abs(n.x));
		base = mix(base, c3.rgb, rings * ornament);
	}

	base *= mix(1.0, 0.8, smoothstep(0.5, 0.95, n.y) * float(kind == 0 && coat != 6));   // (darker along its back)

	float rough = 0.8;
	float spec = 0.35;
	float h = 0.0;
	float amt = 0.0;
	float rim = 0.0;
	vec3 back = vec3(0.0);
	vec3 emit = vec3(0.0);
	float coatk = 0.0;      // (how much of this is the coat itself: moss, dust and glow lie on it)
	float glowk = pattern == 0 ? under : k;

	if (kind == 0 || kind == 12) {
		coatk = 1.0;
		if (coat == 0) {            // fur: strands, clumped, a soft rim
			base *= mix(1.0, 0.8 + 0.4 * clump, mid) * mix(1.0, 0.76 + 0.48 * strand, fine);
			h = strand * 0.6 + clump * 0.4;
			amt = 0.003 * fine;
			rough = 0.82;
			spec = 0.3;
			rim = 0.4;
		} else if (coat == 1) {     // wool: lumps, dark between them
			float lump = texture(noise_tex, rm * 3.4 + 0.5).r;
			base *= mix(1.0, 0.62 + 0.62 * lump, mid) * mix(1.0, 0.85 + 0.3 * grain, fine);
			h = lump * 0.75 + grain * 0.25;
			amt = 0.014 * mid;
			rough = 0.95;
			spec = 0.2;
			rim = 0.6;
		} else if (coat == 2) {     // scales
			float sc = scales(st / unit * 30.0);
			base *= mix(1.0, 0.58 + 0.55 * sc, mid);
			h = sc;
			amt = 0.004 * unit * mid;
			rough = mix(0.62, 0.38, sc);
			spec = 0.5;
		} else if (coat == 3) {     // chitin: glossy, a sheen of the second colour
			base *= 0.86 + 0.28 * grain * fine;
			base += c2.rgb * fres * 0.3;
			h = grain;
			amt = 0.0012 * fine;
			rough = 0.3;
			spec = 0.6;
		} else if (coat == 4) {     // hide: creased, bristled
			float crease = smoothstep(0.0, 0.1, abs(texture(noise_tex, rm * vec3(2.2, 3.4, 1.3) + 0.2).r - 0.5));
			base *= mix(1.0, 0.92 + 0.08 * crease, mid) * mix(1.0, 0.8 + 0.4 * strand, fine);
			h = crease * 0.7 + strand * 0.3;
			amt = 0.003 * mid;
			rough = 0.74;
			spec = 0.35;
			rim = 0.22;
		} else if (coat == 5) {     // feathers lapping
			float fs = scales(vec2(st.x, st.y * 0.6) / unit * 22.0);
			base *= mix(1.0, 0.62 + 0.5 * fs, mid) * mix(1.0, 0.86 + 0.28 * strand, fine);
			h = fs;
			amt = 0.004 * unit * mid;
			rough = 0.7;
			spec = 0.3;
			rim = 0.35;
		} else if (coat == 6) {     // jelly: wet, light through it
			base = mix(base, c2.rgb, fres * 0.6);
			rough = 0.14;
			spec = 0.65;
			rim = 0.8;
			back = base * 0.6;
			emit += base * 0.18;
		} else {                    // rock: plates, cracks lit from within
			float cr = abs(n2 - 0.5) * 2.0;
			float crack = 1.0 - smoothstep(0.03, 0.14, cr);
			base *= 0.6 + 0.6 * grain;
			base *= 1.0 - crack * 0.7;
			h = smoothstep(0.0, 0.3, cr) + grain * 0.3;
			amt = 0.02 * mid;
			rough = 0.92;
			spec = 0.25;
			glowk = max(glowk, crack);
		}
		if (kind == 12) {           // an ear: its inside bare, light through it
			vec3 inner = mix(c3.rgb, vec3(0.78, 0.5, 0.45), 0.35) * (0.75 + 0.3 * grain);
			base = mix(base, inner, COLOR.r);
			back = mix(vec3(0.0), vec3(0.9, 0.35, 0.25) * 0.5, 0.4 + 0.6 * COLOR.r);
			rough = mix(rough, 0.6, COLOR.r);
		}
		// Hard ends (a hoof, a nose) and bare skin (a bird's shanks).
		float hard = smoothstep(0.75, 0.9, COLOR.a) * float(kind == 0);
		float skin = smoothstep(0.3, 0.45, COLOR.a) * (1.0 - hard) * float(kind == 0);
		base = mix(base, bare.rgb * (0.75 + 0.5 * scales(vec2(UV.x * 9.0, UV.y * 14.0))), skin);
		base = mix(base, vec3(0.05, 0.043, 0.04) * (0.7 + 0.6 * grain), hard);
		rough = mix(mix(rough, 0.55, skin), 0.34, hard);
		spec = mix(spec, 0.5, hard);
		amt *= 1.0 - max(hard, skin);
		rim *= 1.0 - max(hard, skin);
		coatk = 1.0 - hard;
	} else if (kind == 1) {         // horn: ridged rings, pale to its tip
		float ridge = sin(UV.y * 150.0 + grain * 2.0) * 0.5 + 0.5;
		vec3 hc = mix(vec3(0.2, 0.15, 0.1), vec3(0.78, 0.68, 0.5), smoothstep(0.0, 0.85, UV.y + COLOR.a));
		base = hc * (0.88 + 0.12 * ridge * (1.0 - UV.y) * (1.0 - COLOR.a)) * (0.85 + 0.3 * n1);
		h = ridge * (1.0 - UV.y) * (1.0 - COLOR.a);
		amt = 0.0035 * unit * mid;
		rough = 0.48;
		spec = 0.45;
	} else if (kind == 2) {         // a claw, a beak
		base = mix(vec3(0.06, 0.05, 0.045), bare.rgb * mix(1.0, 0.25, smoothstep(0.0, 0.3, 0.3 - UV.y)), COLOR.a) * (0.8 + 0.4 * grain);
		rough = 0.32;
		spec = 0.5;
	} else if (kind == 3) {         // bare, wet skin
		base = vec3(0.045, 0.04, 0.04);
		rough = 0.25;
		spec = 0.5;
	} else if (kind == 4) {         // an eye: a dark rim, the iris, the pupil, a wet glint
		float cs = COLOR.a * 2.0 - 1.0;
		float sn = sqrt(max(1.0 - cs * cs, 0.0));
		vec2 q = vec2(sin(UV.x * TAU), cos(UV.x * TAU)) * sn;
		float iris = (1.0 - smoothstep(0.6, 0.68, sn)) * step(0.0, cs);
		vec2 pr = pupil == 1 ? vec2(0.4, 0.15) : (pupil == 2 ? vec2(0.1, 0.44) : vec2(0.27, 0.27));
		float pup = pupil == 3 ? 0.0 : 1.0 - smoothstep(0.85, 1.1, length(q / pr));
		vec3 ic = eye.rgb * (0.55 + 0.6 * (sin(UV.x * TAU * 17.0) * 0.5 + 0.5)) * mix(1.0, 0.35, smoothstep(0.4, 0.66, sn));
		if (pupil == 3) {
			ic = eye.rgb * (0.5 + 0.8 * scales(vec2(UV.x * 26.0, UV.y * 12.0)));
			iris = 1.0;
		}
		base = mix(c1.rgb * 0.22, ic, iris);
		base = mix(base, vec3(0.004), pup * iris);
		base = mix(base, vec3(1.0), (1.0 - smoothstep(0.07, 0.11, length(q - vec2(0.2, 0.24)))) * step(0.0, cs) * 0.9);
		emit += eye.rgb * eye_glow * iris * (1.0 - pup);
		rough = 0.05;
		spec = 0.8;
	} else if (kind == 5) {         // a wing's membrane: veins, eye-spots, light through it
		float cz = sin(UV.x * TAU);
		float vein = smoothstep(0.75, 0.95, abs(sin(cz * 7.0 + UV.y * 5.0 + n1 * 2.0)));
		base = mix(c1.rgb, c2.rgb, smoothstep(0.35, 0.8, UV.y) * 0.6) * (0.85 + 0.3 * grain);
		if (pattern == 2) {
			float dd = length(vec2((UV.y - 0.58) * 2.4, cz - 0.05));
			base = mix(base, c2.rgb, 1.0 - smoothstep(0.3, 0.36, dd));
			base = mix(base, vec3(0.03), (1.0 - smoothstep(0.17, 0.21, dd)));
			base = mix(base, c3.rgb, (1.0 - smoothstep(0.07, 0.1, dd)));
		}
		base *= 1.0 - vein * 0.45;
		rough = 0.5;
		back = base * 0.7;
		glowk = smoothstep(0.3, 0.7, UV.y);
		coatk = 0.0;
	} else if (kind == 6) {         // shell: plates, their growth rings, dark seams
		if (coat == 3) {            // (a beetle's wing cases: glossy, ribbed, a seam down the middle)
			float rib = sin(ru.x * 60.0) * 0.5 + 0.5;
			float seam = 1.0 - smoothstep(0.0, 0.03, abs(ru.x));
			base = c1.rgb * (0.8 + 0.25 * rib) * (0.85 + 0.3 * n1) + c2.rgb * fres * 0.45;
			base *= 1.0 - seam * 0.7;
			h = rib * 0.5 - seam;
			amt = 0.004 * unit * mid;
			rough = 0.22;
			spec = 0.7;
			coatk = 0.3;
		} else {
			float sc = scales(ru.xz * 5.5 + vec2(0.25, 0.0));
			base = mix(c1.rgb * 0.35, mix(c1.rgb, c2.rgb, smoothstep(0.35, 0.95, sc)), smoothstep(0.0, 0.16, sc));
			base *= 0.84 + 0.2 * sin(sc * 34.0) * fine + 0.2 * (n1 - 0.5);
			h = smoothstep(0.0, 0.3, sc) + sin(sc * 34.0) * 0.08;
			amt = 0.012 * unit * mid;
			rough = 0.42;
			spec = 0.5;
			coatk = 0.8;
		}
	} else if (kind == 7 || kind == 8) {   // a mushroom's cap (8: glowing): warts, gills under it, a pale stalk
		vec3 cc = kind == 8 ? c3.rgb : c2.rgb;
		float wart = smoothstep(0.62, 0.68, texture(noise_tex, ru * 6.0 + 0.4).r);
		vec3 capc = mix(cc, vec3(0.95, 0.92, 0.82), wart * 0.8) * (0.85 + 0.3 * grain);
		vec3 gill = vec3(0.86, 0.8, 0.68) * (0.6 + 0.4 * smoothstep(0.2, 0.8, sin(UV.x * TAU * 30.0) * 0.5 + 0.5));
		base = mix(capc, gill, COLOR.r);
		if (kind == 8) {
			base = mix(vec3(0.75, 0.8, 0.8), cc, COLOR.a);
			emit += cc * (1.0 + glow) * (0.25 + 0.9 * COLOR.a) * (0.85 + 0.15 * sin(TIME * 1.7 + ru.z * 9.0));
		}
		rough = 0.5;
		spec = 0.4;
		back = base * 0.25;
	} else if (kind == 9) {         // a plume, a quill: the accent colour from a dark root, a pale tip, its barbs
		float cz = sin(UV.x * TAU);
		float barb = sin((abs(cz) * 5.0 + UV.y * 26.0) * 3.0) * 0.5 + 0.5;
		base = mix(c1.rgb * 0.5, c3.rgb, smoothstep(0.05, 0.45, UV.y));
		base = mix(base, mix(c3.rgb, c2.rgb, 0.7), smoothstep(0.78, 0.98, UV.y));
		base *= (0.8 + 0.25 * barb * fine) * (1.0 - 0.5 * (1.0 - smoothstep(0.0, 0.12, abs(cz))) * mid);
		rough = 0.6;
		spec = 0.35;
		rim = 0.3;
		back = c3.rgb * 0.3;
	} else if (kind == 10) {        // flight feathers: rows along the wing, barred, pale-tipped
		float cz = sin(UV.x * TAU);
		float span = UV.y;
		float row = fract(span * 16.0);
		float gap = smoothstep(0.0, 0.12, row) * smoothstep(1.0, 0.84, row);
		float bar = smoothstep(0.3, 0.7, sin(cz * 14.0 + n1 * 3.0) * 0.5 + 0.5);
		base = c1.rgb * (0.7 + 0.32 * gap);
		base = mix(base, c2.rgb, bar * (pattern == 2 ? 0.32 : 0.12));
		base = mix(base, c2.rgb, smoothstep(0.6, 0.98, cz) * 0.5);
		if (eyespot > 0.0) {        // (eye-spots at every third feather's end)
			float sp3 = span * 16.0 / 3.0;
			float dd = length(vec2((fract(sp3) - 0.5) * 2.2, (cz - 0.66) * 2.6));
			base = mix(base, c3.rgb, (1.0 - smoothstep(0.4, 0.46, dd)) * eyespot);
			base = mix(base, c2.rgb, (1.0 - smoothstep(0.26, 0.3, dd)) * eyespot);
			base = mix(base, vec3(0.03), (1.0 - smoothstep(0.13, 0.16, dd)) * eyespot);
		}
		base *= 0.85 + 0.3 * strand * fine;
		h = gap;
		amt = 0.004 * unit * mid;
		rough = 0.66;
		spec = 0.3;
		rim = 0.3;
		back = base * 0.2;
	} else {                        // a pack: wicker (a: its cloth, dyed)
		float weave = sin(UV.x * TAU * 22.0) * sin(UV.y * 70.0);
		vec3 wick = vec3(0.5, 0.36, 0.2) * (0.7 + 0.3 * weave);
		vec3 cloth = c3.rgb * (0.75 + 0.3 * sin(UV.y * 60.0) * sin(UV.x * TAU * 3.0)) * (0.85 + 0.3 * grain);
		base = mix(wick, cloth, COLOR.a);
		h = weave;
		amt = 0.003 * (1.0 - COLOR.a) * mid;
		rough = 0.85;
	}

	// Moss on what faces the sky, dust low on its legs.
	float mossk = moss * coatk * smoothstep(0.25, 0.75, n.y + (n2 - 0.5) * 0.9);
	base = mix(base, vec3(0.16, 0.27, 0.07) * (0.6 + 0.8 * grain), mossk);
	rough = mix(rough, 0.95, mossk);
	float dust = dusty * coatk * (1.0 - smoothstep(0.0, 0.2 * tall, ru.y)) * (0.35 + 0.4 * n1);
	base = mix(base, vec3(0.22, 0.18, 0.13), dust);

	if (amt > 0.0) {
		NORMAL = relief(NORMAL, VERTEX, h, amt);
	}
	ALBEDO = base + base * fres * rim * 0.5;
	ROUGHNESS = rough;
	SPECULAR = spec;
	RIM = rim * 0.5;
	RIM_TINT = 0.7;
	BACKLIGHT = back;
	if (coat == 3 && (kind == 0 || kind == 6)) {
		CLEARCOAT = 0.5;
		CLEARCOAT_ROUGHNESS = 0.2;
	}
	EMISSION = emit + vec3(1.0, 0.25, 0.15) * flash + c2.rgb * glow * glowk * coatk * (0.7 + 0.3 * sin(TIME * 2.0 + n1 * 6.0));
}
