// The red fox's coat (CosmosFox), physically based: fur in strands laid through the whole of it and
// in clumps where it rests (CUSTOM0 xyz - the detail rides with the bones), each strand banded - a dark root, the
// coat's colour, a pale tip; deeper red along the back, golden down the flanks (CUSTOM0 w: how far a place faces
// up); the white (COLOR r: chin, throat, chest, belly, the tail's tip) and the black (g: the stockings, the ears'
// backs) meeting the red in a ragged line of hairs; a soft rim of light where the fur stands against it. The
// ears (a 0.75) thin - their insides bare and pink, the light coming through them; the nose (a 0.5) black, wet,
// pebbled; the eyes (b; a: how far round to the front) - a dark rim, an amber iris with its fibres and a darker
// edge, a slit pupil, wet. A flash when hit.
shader_type spatial;
render_mode diffuse_lambert_wrap, cull_back;

uniform vec4 c1 : source_color = vec4(0.85, 0.42, 0.15, 1.0);
uniform vec4 c2 : source_color = vec4(0.95, 0.92, 0.88, 1.0);
uniform float flash = 0.0;
uniform sampler3D noise_tex : filter_linear, repeat_enable;

varying vec3 rest;
varying float upk;
varying vec3 fn;   // (the way its skin faces, smoothed over the whole of it: UV2 its x and z)

void vertex() {
	rest = CUSTOM0.xyz;
	upk = CUSTOM0.w;
	fn = dot(UV2, UV2) > 0.0001 ? vec3(UV2.x, upk, UV2.y) : NORMAL;
}

// The normal `nrm` tilted by the relief `h` (`amt` high) - from how h changes across the screen.
vec3 relief(vec3 nrm, vec3 pos, float h, float amt) {
	vec3 dpx = dFdx(pos);
	vec3 dpy = dFdy(pos);
	vec3 r1 = cross(dpy, nrm);
	vec3 r2 = cross(nrm, dpx);
	float det = dot(dpx, r1);
	vec3 g = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2) * amt;
	return normalize(abs(det) * nrm - g);
}

// The hairs at `p` (`k` a metre across and along them), lying back and down its flanks, back over its back, down its front
// (`w` how much of each): through the whole animal, so they run on from its body into its legs, neck and brush.
float hairs(vec3 p, vec3 w, vec2 k, float z) {
	float o = 0.0;
	if (w.x > 0.0) {
		o += textureLod(noise_tex, vec3((p.y * 0.912 + p.z * 0.41) * k.x, (p.z * 0.912 - p.y * 0.41) * k.y, z), 0.0).r * w.x;
	}
	if (w.y > 0.0) {
		o += textureLod(noise_tex, vec3(p.xz * k, z), 0.0).r * w.y;
	}
	if (w.z > 0.0) {
		o += textureLod(noise_tex, vec3(p.xy * k, z), 0.0).r * w.z;
	}
	return o;
}

void fragment() {
	float white = COLOR.r;
	float black = COLOR.g;
	float ear = smoothstep(0.7, 0.72, COLOR.a) * (1.0 - smoothstep(0.78, 0.8, COLOR.a)) * (1.0 - step(0.5, COLOR.b));
	// How fine a detail still reads here (fading what would shimmer far off).
	float px = length(fwidth(rest));
	float fine = 1.0 - smoothstep(0.0015, 0.007, px);
	float mid = 1.0 - smoothstep(0.006, 0.03, px);
	// The fur: long strands along the part, finer ones between them, clumps and broad tone where it rests.
	vec3 lie = pow(abs(normalize(fn)), vec3(5.0));
	lie = max(lie / (lie.x + lie.y + lie.z) - 0.04, vec3(0.0));
	lie /= lie.x + lie.y + lie.z;
	float strand = hairs(rest, lie, vec2(38.0, 4.5), 0.37);
	float hair = hairs(rest, lie, vec2(105.0, 12.0), 0.11);
	float clump = texture(noise_tex, rest * 3.3 + vec3(0.2, 0.5, 0.1)).r;
	float tone = texture(noise_tex, rest * 1.1 + vec3(0.7, 0.1, 0.4)).r;
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fres = pow(1.0 - ndv, 3.0);

	// The red coat: deeper along the spine, golden low on the flanks; each hair dark at its root, pale at its tip.
	vec3 red = c1.rgb;
	vec3 gold = mix(red, vec3(0.93, 0.68, 0.38), 0.34);
	vec3 deep = red * vec3(0.74, 0.6, 0.52);
	vec3 coat = mix(gold, red, smoothstep(-0.55, 0.15, upk));
	coat = mix(coat, deep, smoothstep(0.5, 0.95, upk) * 0.55);
	coat *= (0.9 + 0.2 * tone) * mix(1.0, 0.84 + 0.32 * clump, mid);
	coat = mix(coat, coat * 0.6, smoothstep(0.58, 0.8, hair) * 0.4 * fine);            // (the dark guard hairs)
	coat = mix(coat, coat * 1.22 + 0.025, smoothstep(0.55, 0.85, strand) * 0.3 * fine);  // (the pale tips)
	// The white: cream, shaded cool between its strands. The black: a brown-black, the hairs catching a little light.
	vec3 cream = c2.rgb * mix(1.0, 0.86 + 0.16 * strand, fine) * (0.94 + 0.08 * clump);
	vec3 sable = mix(vec3(0.055, 0.075, 0.1), vec3(0.075, 0.07, 0.15), smoothstep(0.7, 1.0, rest.y)) * (0.75 + 0.6 * strand * fine);
	// (where they meet the red: a ragged line - the hairs of one lying over the other)
	float rag = (strand - 0.5) * 0.42 * mid;
	vec3 base = mix(coat, cream, smoothstep(0.3, 0.7, white + rag));
	// (a ringed mark on its shoulder and its haunch, a dusky crown)
	float dm = min(length((rest.zy - vec2(-0.36, 0.66)) / vec2(0.085, 0.1)), length((rest.zy - vec2(0.42, 0.63)) / vec2(0.1, 0.12)));
	float mark = smoothstep(0.35, 0.75, sin(dm * 9.0 - 0.6)) * (1.0 - smoothstep(0.9, 1.0, dm)) * smoothstep(0.05, 0.075, abs(rest.x));
	base = mix(base, vec3(0.16, 0.2, 0.36), mark * 0.85 * (1.0 - black));
	base = mix(base, vec3(0.22, 0.2, 0.34), smoothstep(1.08, 1.11, rest.y) * smoothstep(-0.95, -0.86, rest.z) * (1.0 - ear) * step(0.9, COLOR.a) * (1.0 - white) * step(rest.z, -0.6) * 0.8);
	base = mix(base, sable, smoothstep(0.3, 0.7, black + rag * 0.8));
	float rough = 0.78;
	float spec = 0.3;
	float rim = 0.55;
	float h = strand * 0.55 + hair * 0.45;
	float amt = 0.0022 * fine;
	vec3 back = mix(c1.rgb, c2.rgb, white) * 0.1 * (1.0 - black);
	vec3 emit = vec3(0.0);
	float coatk = 1.0;

	// The ears: thin - their insides bare, pink-grey behind pale hairs; the sun through them.
	if (ear > 0.0) {
		vec3 inside = mix(vec3(0.72, 0.5, 0.45), c2.rgb, 0.45 + 0.4 * smoothstep(0.45, 0.8, strand));
		base = mix(base, inside, ear * smoothstep(0.25, 0.7, white) * (1.0 - smoothstep(0.3, 0.7, black)));
		back = mix(back, vec3(0.95, 0.38, 0.24) * 0.55, ear);
		rim *= 1.0 - 0.4 * ear;
	}
	// The nose: black, wet, finely pebbled.
	if (COLOR.b < 0.5 && COLOR.a > 0.4 && COLOR.a < 0.6) {
		float peb = texture(noise_tex, rest * 60.0).r;
		base = mix(vec3(0.016, 0.014, 0.014), vec3(0.2, 0.17, 0.16), white) * (0.8 + 0.4 * peb);
		h = peb;
		amt = 0.0008 * fine;
		rough = 0.2 + 0.1 * peb;
		spec = 0.6;
		rim = 0.0;
		back = vec3(0.0);
		coatk = 0.0;
	}
	// The eyes: a dark rim, the amber iris - its fibres, a darker edge - a slit pupil; wet.
	if (COLOR.b > 0.5) {
		float k = COLOR.a;
		float sn = sin(3.14159 * clamp(k, 0.0, 1.0));
		float front = smoothstep(0.5, 0.56, k);
		vec2 q = vec2(cos(UV.x * 6.2832), sin(UV.x * 6.2832)) * sn;
		float r = length(q);
		float iris = (1.0 - smoothstep(0.74, 0.82, r)) * front;
		float fibre = texture(noise_tex, vec3(UV.x * 9.0, 0.3, 0.6)).r;
		vec3 amber = mix(vec3(0.35, 0.7, 0.95), vec3(0.08, 0.24, 0.55), smoothstep(0.2, 0.78, r)) * (0.78 + 0.44 * fibre);
		amber *= mix(1.0, 0.45, smoothstep(0.6, 0.8, r));                       // (the iris's darker edge)
		float pupil = 1.0 - smoothstep(0.85, 1.12, length(q / vec2(0.15, 0.5)));
		vec3 ec = mix(vec3(0.02, 0.016, 0.014), amber * COLOR.b, iris);
		ec = mix(ec, vec3(0.004), pupil * front);
		ec = mix(ec, vec3(1.0), (1.0 - smoothstep(0.05, 0.1, length(q - vec2(0.2, 0.3)))) * front * 0.85);   // (a glint)
		base = ec;
		h = 0.0;
		amt = 0.0;
		rough = 0.04;
		spec = 0.85;
		rim = 0.0;
		back = vec3(0.0);
		coatk = 0.0;
	}
	// Its tail's petals: gold at the root, glassy teal to violet, a pale vein down the middle and finer ones off it, the
	// edge bright - the light coming through.
	if (COLOR.a > 0.2 && COLOR.a < 0.4) {
		float f = COLOR.r;
		float cz = sin(UV.x * 6.2832);
		vec3 teal = vec3(0.05, 0.2, 0.32);
		vec3 viol = vec3(0.36, 0.24, 0.52);
		vec3 glass = mix(teal, viol, smoothstep(0.3, 0.85, f + (tone - 0.5) * 0.7 + (COLOR.g - 0.5) * 0.25));
		glass = mix(glass, vec3(0.85, 0.5, 0.3), smoothstep(0.56, 0.68, clump) * 0.6);
		base = mix(mix(c2.rgb, c1.rgb, 0.45), glass, smoothstep(0.05, 0.34, f + abs(cz) * 0.08));
		float vein = 1.0 - smoothstep(0.02, 0.1, abs(cz));
		float fan = smoothstep(0.86, 0.98, sin((f * 26.0 - abs(cz) * 7.0)) * 0.5 + 0.5) * 0.45;
		float edge = smoothstep(0.8, 0.95, abs(cz)) + smoothstep(0.88, 1.0, f);
		base = mix(base, vec3(0.93, 0.86, 0.62), max(vein, fan * mid) * (1.0 - 0.5 * f));
		base = mix(base, vec3(0.5, 0.85, 0.95), clamp(edge, 0.0, 1.0) * smoothstep(0.15, 0.4, f) * 0.85);
		h = 0.0;
		amt = 0.0;
		rough = 0.28;
		spec = 0.55;
		rim = 0.3;
		back = base * 0.55;
		emit = vec3(0.12, 0.3, 0.38) * clamp(edge, 0.0, 1.0) * smoothstep(0.15, 0.4, f) * 0.5;
		coatk = 1.0;
	}
	if (amt > 0.0) {
		NORMAL = relief(NORMAL, VERTEX, h, amt);
	}
	// Fur against the light: its tips lit - a soft bright edge.
	ALBEDO = base + base * fres * rim * 0.55 * coatk;
	ROUGHNESS = rough;
	SPECULAR = spec;
	RIM = rim * 0.45 * coatk;
	RIM_TINT = 0.75;
	BACKLIGHT = back;
	if (coatk < 0.5) {
		CLEARCOAT = 0.6;
		CLEARCOAT_ROUGHNESS = 0.08;
	}
	EMISSION = emit + vec3(1.0, 0.25, 0.15) * flash;
}
