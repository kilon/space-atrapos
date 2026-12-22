// The aeromanta (CosmosAeromanta): a sky manta's skin and its motion, physically based.
// Moving: waves travelling from the body out to the wing tips (`phase` the beat, `wave` how deep: a glide ~0.15,
// swimming hard 1), the normals bent with them; the whip tail (UV2.x: how far along it) rippling and trailing a
// turn (`bend`). Its skin: wet and smooth, set with fine denticles; the back deep in c1, a shade lighter along
// the spine and darker at the tips, clean pale shoulder marks in c2 (a chevron swept back along the wings); the
// belly pale (c2), shaded toward the margins - no blotches; the fin's rays showing as faint ribs out along the
// wings, and the wings thin: the sun comes through them, strongest toward the edges; five gill slits each side
// under the head, the wide mouth dark; the eyes (COLOR.g) dark glass ringed with a pale iris; the fins (COLOR.b)
// as the back, pale inside. A flash when hit.
shader_type spatial;
render_mode cull_back;

uniform vec4 c1 : source_color = vec4(0.2, 0.35, 0.6, 1.0);
uniform vec4 c2 : source_color = vec4(0.85, 0.9, 1.0, 1.0);
uniform vec4 c3 : source_color = vec4(0.95, 0.5, 0.14, 1.0);   // (its wings' leading band)
uniform vec4 c4 : source_color = vec4(0.42, 0.2, 0.55, 1.0);   // (its wings' webs)
uniform vec4 glow : source_color = vec4(0.3, 0.62, 0.82, 1.0); // (its horns, its ribbons)
uniform float span = 1.45;
uniform float phase = 0.0;
uniform float wave = 0.3;
uniform float bend = 0.0;
uniform float flash = 0.0;
uniform sampler3D noise_tex : filter_linear, repeat_enable;

varying vec3 v_obj;
varying vec3 v_on;

float wave_y(float a, float z) {
	return wave * 0.3 * pow(smoothstep(0.07, 1.0, a), 1.3) * sin(phase - a * 3.4 - (z + 0.5) * 1.3);
}

void vertex() {
	v_obj = VERTEX;
	v_on = NORMAL;
	float t = UV2.x;
	if (t <= 0.0) {
		float a = clamp(abs(VERTEX.x) / span, 0.0, 1.0);
		float w = wave_y(a, VERTEX.z);
		float da = 0.01;
		float gx = (wave_y(min(a + da, 1.0), VERTEX.z) - w) / (da * span) * sign(VERTEX.x);
		float gz = (wave_y(a, VERTEX.z + 0.01) - w) / 0.01;
		VERTEX.y += w;
		NORMAL = normalize(vec3(NORMAL.x - gx * NORMAL.y, NORMAL.y, NORMAL.z - gz * NORMAL.y));
	} else {
		float amp = 0.3 + wave;
		VERTEX.x += sin(phase * 1.3 - t * 7.0) * 0.1 * t * amp + bend * t * t * 0.7;
		VERTEX.y += sin(phase * 0.9 - t * 5.0) * 0.05 * t * amp - t * t * 0.05;
	}
}

void fragment() {
	float n = texture(noise_tex, v_obj * 1.5).r;
	float n2 = texture(noise_tex, v_obj * 6.0 + 3.1).r;
	float ax = abs(v_obj.x);
	float a = clamp(ax / span, 0.0, 1.0);
	float z = v_obj.z;
	float top = smoothstep(-0.25, 0.25, v_on.y);
	float px = length(fwidth(v_obj));
	float fine = 1.0 - smoothstep(0.002, 0.008, px);
	float mid = 1.0 - smoothstep(0.008, 0.03, px);
	float dent = texture(noise_tex, v_obj * 43.0 + 1.7).r;   // (the denticles: a fine tooth to the skin)
	float tail = step(0.0001, UV2.x);
	// How thin it is here: the body's dome thick, the wings thin - thinnest at their edges.
	float chordk = 1.0 - smoothstep(0.0, 0.35, min(UV.y, 1.0 - UV.y) * 2.0) * 0.6;
	float thin = smoothstep(0.06, 0.6, a) * chordk * (1.0 - tail);
	// The fin's rays: faint ribs running out along the wings.
	float ray = sin(UV.y * 6.2832 * 22.0 + n * 1.5);
	float rays = (ray * 0.5 + 0.5) * smoothstep(0.14, 0.4, a) * (1.0 - tail) * (1.0 - smoothstep(0.005, 0.014, px));
	// The back: deep, a shade lighter along the spine, the tips darker; the pale shoulder marks - a clean chevron.
	vec3 back = c1.rgb * (0.8 + 0.4 * n) * mix(1.0, 0.94 + 0.12 * dent, fine);
	back *= mix(1.18, 1.0, smoothstep(0.0, 0.22, a));
	float zc = -0.32 + ax * 0.55;   // (its arms swept back along the wings)
	float chev = 1.0 - smoothstep(0.035, 0.11 * (1.0 - a * 0.6) + 0.02, abs(z - zc + (n - 0.5) * 0.03));
	chev *= smoothstep(0.07, 0.17, ax) * (1.0 - smoothstep(0.42, 0.66, ax));
	back = mix(back, c2.rgb * 0.8 * (0.9 + 0.14 * n2), smoothstep(0.62, 0.68, n2) * (1.0 - smoothstep(0.1, 0.24, a)) * 0.55);
	// The wings: an orange band behind the leading edge - its edge wandering - violet webs behind it to blue at the
	// margin, ringed spots on them; three long bones out to the points, the leading edge gold.
	float wing = smoothstep(0.12, 0.26, a + (n - 0.5) * 0.1) * (1.0 - tail);
	float cc = UV.y;
	float bandk = 1.0 - smoothstep(0.02, 0.05, cc - 0.26 - 0.16 * sin(a * 9.0) * a - (n - 0.5) * 0.2);
	vec3 web = mix(c4.rgb, c1.rgb * vec3(0.8, 1.1, 1.5), smoothstep(0.35, 0.95, cc + (n - 0.5) * 0.5)) * (0.8 + 0.4 * n2);
	vec2 sp = vec2(a * 9.0, cc * 4.5);
	vec2 spi = floor(sp);
	float sk = fract(sin(dot(spi, vec2(12.99, 78.2))) * 43758.5);
	float sr = length((fract(sp) - 0.5) * vec2(1.0, 1.0)) * (1.5 + sk);
	web = mix(web, mix(glow.rgb, c3.rgb, step(0.5, sk)) * 0.85, step(0.45, sk) * (smoothstep(0.62, 0.56, sr) - smoothstep(0.4, 0.34, sr) + smoothstep(0.2, 0.14, sr)) * 0.75);
	vec3 orange = mix(c3.rgb, c2.rgb, smoothstep(0.55, 0.66, n2) * 0.5) * (0.85 + 0.25 * n);
	vec3 skinw = mix(web, orange, bandk);
	float bone = 0.0;
	for (int i = 0; i < 3; i++) {   // (from the shoulder out to each point)
		float ap = 0.3 + 0.25 * float(i);
		float want = mix(0.12, 1.0, pow(clamp(a / ap, 0.0, 1.0), 2.4));
		bone = max(bone, (1.0 - smoothstep(0.012, 0.03, abs(cc - want))) * step(a, ap));
	}
	skinw = mix(skinw, c1.rgb * 0.45, bone * 0.85);
	skinw = mix(skinw, mix(c2.rgb, c3.rgb, 0.35), 1.0 - smoothstep(0.02, 0.045, cc));
	back = mix(back, skinw, wing);
	back *= 1.0 - rays * 0.07;
	// The belly: pale, shaded toward the margins.
	vec3 belly = c2.rgb * (0.9 + 0.1 * n) * mix(1.0, 0.96 + 0.08 * dent, fine);
	belly = mix(belly, mix(c2.rgb, c1.rgb, 0.55) * 0.75, smoothstep(0.5, 1.0, a) * 0.6);
	belly = mix(belly, mix(skinw, c2.rgb, 0.12), wing);
	belly *= 1.0 - rays * 0.05;
	// Its gill slits (five each side under the head) and the mouth.
	float below = 1.0 - top;
	float slit_band = smoothstep(0.08, 0.1, ax) * (1.0 - smoothstep(0.19, 0.21, ax)) * step(-0.39, z) * step(z, -0.2);
	float slit = (1.0 - smoothstep(0.003, 0.006, abs(fract((z + 0.39) / 0.038) - 0.5) * 0.038)) * slit_band;
	float hole = slit * below;
	belly = mix(belly, vec3(0.04, 0.035, 0.04), hole);
	vec3 col = mix(belly, back, top);
	if (tail > 0.5) {
		col = c1.rgb * 0.7 * (0.85 + 0.25 * n2);   // (the tail: dark all round)
	}
	float rough = 0.34 + 0.14 * dent * fine + 0.06 * n2;
	float spec = 0.45;
	float coat = 0.45 * (1.0 - hole);
	float h = rays * 0.6 + dent * 0.25 * fine - hole;
	float amt = 0.004 * mid;
	// The fins: the back's colour, a paler inside to the cephalic fins.
	if (COLOR.b > 0.5) {
		float tipk = tail > 0.5 ? smoothstep(0.02, 0.4, UV2.x) : smoothstep(-0.6, -0.3, z) * step(z, 0.0);
		col = mix(c1.rgb * 0.7, glow.rgb, tipk) * (0.85 + 0.25 * n2);
		thin = 0.5;
		h = dent * 0.25 * fine;
	}
	// The head: its skull's back violet-grey, the face and the jaw cream, a line of the mouth's dark between.
	if (COLOR.r > 0.5) {
		float face = smoothstep(0.35, 0.05, v_on.y + (n - 0.5) * 0.3 + smoothstep(-0.8, -0.95, z) * -0.45);
		col = mix(c1.rgb * (0.75 + 0.4 * n), c2.rgb * (0.92 + 0.1 * n2), face);
		col = mix(col, c3.rgb, smoothstep(0.6, 0.68, n2) * (1.0 - face) * 0.6);
		float inside = smoothstep(0.55, 0.85, -v_on.y) * step(-0.09, v_obj.y) * step(z, -0.62) + smoothstep(0.55, 0.85, v_on.y) * step(v_obj.y, -0.055) * step(-0.95, z) * step(v_obj.y, -0.02 + (z + 0.6) * 0.34);
		col = mix(col, vec3(0.16, 0.03, 0.05), clamp(inside, 0.0, 1.0));
		float nos = 1.0 - smoothstep(0.006, 0.01, length(vec2(z + 0.995, ax - 0.02)));
		col = mix(col, vec3(0.03), nos * step(0.0, v_on.y));
		thin = 0.0;
		rays = 0.0;
		h = dent * 0.25 * fine;
	}
	// The eyes: dark glass, a pale iris round the pupil - looking out to the side.
	if (COLOR.g > 0.5) {
		float outk = abs(normalize(v_on).x);
		float iris = smoothstep(0.5, 0.62, outk) * (1.0 - smoothstep(0.78, 0.86, outk));
		col = mix(vec3(0.015, 0.015, 0.02), mix(c2.rgb, vec3(0.75, 0.62, 0.3), 0.6) * 0.32 * (0.8 + 0.4 * n2), iris);
		rough = 0.05;
		spec = 0.8;
		coat = 1.0;
		thin = 0.0;
		amt = 0.0;
	}
	if (amt > 0.0) {
		vec3 dpx = dFdx(VERTEX);
		vec3 dpy = dFdy(VERTEX);
		vec3 r1 = cross(dpy, NORMAL);
		vec3 r2 = cross(NORMAL, dpx);
		float det = dot(dpx, r1);
		vec3 gr = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2) * amt;
		NORMAL = normalize(abs(det) * NORMAL - gr);
	}
	// (a wet, living sheen at a slant)
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = col + c2.rgb * pow(1.0 - ndv, 4.0) * 0.07;
	ROUGHNESS = rough;
	METALLIC = 0.0;
	SPECULAR = spec;
	CLEARCOAT = coat;
	CLEARCOAT_ROUGHNESS = 0.1;
	// The sun through the wings: seen from under it they glow in its own colours, the rays darker lines.
	BACKLIGHT = mix(col, c2.rgb, 0.15) * thin * (0.6 - 0.2 * rays);
	EMISSION = vec3(1.0, 0.25, 0.15) * flash + glow.rgb * COLOR.b * tail * smoothstep(0.05, 0.5, UV2.x) * 0.35;
}
