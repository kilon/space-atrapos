// ECurve materials' "picture" layer (ec_layers.gdshaderinc): the towns' painted pictures - building.gdshader's
// picture() and its helpers, ported as they are (prefixed ecp_). `id` which picture, `uv` 0..1 across and up it.
// The palette's colours stand for the town's: EC_PIC_PALE / RED / TRIM / DARK (below) and t_gilt the gilt.
#define EC_PIC_PALE p_second
#define EC_PIC_RED p_iron
#define EC_PIC_TRIM p_lamp
#define EC_PIC_DARK p_screen

float ecp_hash(vec3 p) {
	return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

vec3 ecp_srgb(float r, float g, float b) {
	return pow(vec3(r, g, b), vec3(2.2));
}

float ecp_inked(float d, float aa) {
	return 1.0 - smoothstep(-aa, aa, d);
}

float ecp_sd_seg(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a, ba = b - a;
	return length(pa - ba * clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0));
}

float ecp_sd_ell(vec2 p, vec2 c, vec2 r) {   // (near enough to an ellipse's distance: a circle's, scaled)
	return (length((p - c) / r) - 1.0) * min(r.x, r.y);
}

float ecp_sd_tri(vec2 p, vec2 a, vec2 b, vec2 c) {
	vec2 e0 = b - a, e1 = c - b, e2 = a - c;
	vec2 v0 = p - a, v1 = p - b, v2 = p - c;
	vec2 q0 = v0 - e0 * clamp(dot(v0, e0) / dot(e0, e0), 0.0, 1.0);
	vec2 q1 = v1 - e1 * clamp(dot(v1, e1) / dot(e1, e1), 0.0, 1.0);
	vec2 q2 = v2 - e2 * clamp(dot(v2, e2) / dot(e2, e2), 0.0, 1.0);
	float s = sign(e0.x * e2.y - e0.y * e2.x);
	vec2 d = min(min(vec2(dot(q0, q0), s * (v0.x * e0.y - v0.y * e0.x)), vec2(dot(q1, q1), s * (v1.x * e1.y - v1.y * e1.x))),
		vec2(dot(q2, q2), s * (v2.x * e2.y - v2.y * e2.x)));
	return -sqrt(d.x) * sign(d.y);
}

// One running spiral in its cell (p: -1..1 across it).
float ecp_spiral(vec2 p) {
	float r = length(p);
	float a = atan(p.y, p.x) / 6.2831853;
	float sp = fract(a + r * 1.6);
	return (1.0 - smoothstep(0.1, 0.17, abs(sp - 0.5))) * (1.0 - smoothstep(0.78, 0.86, r));
}

// The running wave (x: along, in repeats; y: 0 at its foot .. 1): the sea, each wave rising and curling over.
float ecp_wave(float x, float y, float aa) {
	vec2 p = vec2(fract(x), y);
	vec2 q = p - vec2(0.5, 0.6);
	float r = length(q);
	float sea = p.y - 0.34;
	float curl = abs(r - 0.22) - 0.07;
	if (q.x < 0.0 && q.y < 0.0 && q.y < 0.36 * q.x) {
		curl = length(q - vec2(-0.207, -0.075)) - 0.07;   // (open under its tip: the curl's round end)
	}
	// (the wave's back: rising out of the sea to the curl's side)
	float rise = max(max(p.y - 0.34 - 0.27 * smoothstep(1.0, 0.72, p.x), 0.5 - p.x), 0.22 - r);
	return max(max(ecp_inked(sea, aa), ecp_inked(curl, aa)), ecp_inked(rise, aa));
}

// A dolphin (about 1 long, its nose to +x, its back's middle a little over the origin): x its body, y its pale
// belly, z its stripe and eye.
vec3 ecp_dolphin(vec2 q, float aa) {
	float la = length(q - vec2(0.0, -0.32));
	float lc = length(q - vec2(0.0, -0.62));
	float body = max(la - 0.5, 0.62 - lc);
	body = min(body, ecp_sd_tri(q, vec2(-0.02, 0.165), vec2(0.13, 0.15), vec2(-0.1, 0.31)));     // (its back fin)
	body = min(body, ecp_sd_tri(q, vec2(-0.44, -0.2), vec2(-0.67, -0.12), vec2(-0.6, -0.43)));   // (its tail)
	body = min(body, ecp_sd_seg(q, vec2(0.45, -0.215), vec2(0.57, -0.275)) - 0.022);             // (its beak)
	body = min(body, ecp_sd_tri(q, vec2(0.14, -0.01), vec2(0.27, -0.055), vec2(0.1, -0.2)));     // (a flipper)
	float b = ecp_inked(body, aa);
	float belly = ecp_inked(lc - 0.69, aa) * b;
	float mark = max(ecp_inked(abs(la - 0.415) - 0.012, aa) * ecp_inked(body + 0.03, aa), ecp_inked(length(q - vec2(0.37, -0.03)) - 0.02, aa));
	return vec3(b, belly, mark);
}

void ecp_put_dolphin(inout vec3 col, vec2 p, vec2 at, float s, float ang, float flip, float aa) {
	vec2 q = p - at;
	q = vec2(q.x * cos(ang) + q.y * sin(ang), -q.x * sin(ang) + q.y * cos(ang)) / s;
	q.x *= flip;
	vec3 d = ecp_dolphin(q, aa / s);
	col = mix(col, ecp_srgb(0.13, 0.27, 0.55), d.x);
	col = mix(col, ecp_srgb(0.95, 0.93, 0.84), d.y);
	col = mix(col, ecp_srgb(0.86, 0.6, 0.2), d.z * (1.0 - d.y));
	col = mix(col, vec3(0.01), ecp_inked(length(q - vec2(0.37, -0.03)) - 0.012, aa / s));
}

// A lily's flower at the origin (up +y): 1 where its petals are, 2 its anthers.
float ecp_lily(vec2 q, float aa) {
	float pet = ecp_sd_ell(q, vec2(0.0, 0.045), vec2(0.016, 0.05));
	for (int k = -1; k <= 1; k += 2) {
		vec2 c = vec2(float(k) * 0.06, 0.0);
		pet = min(pet, max(abs(length(q - c) - 0.06) - 0.013, -q.y - 0.004));
	}
	float an = min(min(length(q - vec2(-0.032, 0.085)), length(q - vec2(0.032, 0.085))), length(q - vec2(0.0, 0.112))) - 0.012;
	return max(ecp_inked(pet, aa), 2.0 * ecp_inked(an, aa));
}

// A wall fresco's frame (p in its own metres-like units, `size` its far corner).
void ecp_framed(inout vec3 col, vec2 p, vec2 size, float aa) {
	float e = min(min(p.x, size.x - p.x), min(p.y, size.y - p.y));
	col = mix(col, ecp_srgb(0.93, 0.9, 0.8), ecp_inked(e - 0.075, aa));
	col = mix(col, ecp_srgb(0.5, 0.1, 0.07), ecp_inked(e - 0.055, aa));
	col = mix(col, ecp_srgb(0.1, 0.07, 0.06), ecp_inked(abs(e - 0.085) - 0.005, aa));
}

// Picture `id` at (u, v) of its quad: its colour, .a how much of it is gilt.
vec4 ecp_picture(int id, vec2 uv, float aa) {
	vec3 col = vec3(0.5);
	float gilt = 0.0;
	if (id == 1) {
		// Dolphins over the sea's floor (2 x 1).
		vec2 p = vec2(uv.x * 2.0, uv.y);
		aa *= 2.0;
		col = ecp_srgb(0.72, 0.86, 0.9);
		float rip = sin(p.x * 9.0 + sin(p.y * 7.0) * 1.5) * sin(p.y * 11.0 + p.x * 3.0);
		col = mix(col, ecp_srgb(0.52, 0.74, 0.88), smoothstep(0.2, 0.7, rip) * 0.6);
		float floor_y = 0.17 + 0.035 * sin(p.x * 8.0) + 0.02 * sin(p.x * 21.0 + 1.0);
		col = mix(col, ecp_srgb(0.82, 0.62, 0.3), ecp_inked(p.y - floor_y, aa));
		col = mix(col, ecp_srgb(0.55, 0.2, 0.12), ecp_inked(abs(p.y - floor_y) - 0.008, aa));
		col = mix(col, ecp_srgb(0.2, 0.42, 0.75), ecp_inked(length(vec2(fract(p.x * 4.0 + 0.3) - 0.5, (p.y - 0.12) * 4.0)) - 0.16, aa * 4.0) * step(p.y, floor_y));
		ecp_put_dolphin(col, p, vec2(0.56, 0.6), 0.62, 0.22, 1.0, aa);
		ecp_put_dolphin(col, p, vec2(1.42, 0.62), 0.6, -0.18, -1.0, aa);
		ecp_put_dolphin(col, p, vec2(1.0, 0.36), 0.4, 0.05, 1.0, aa);
		ecp_framed(col, p, vec2(2.0, 1.0), aa);
	} else if (id == 2) {
		// The bull leapers (2 x 1): the charging bull, one vaulting over its back, one behind it.
		vec2 p = vec2(uv.x * 2.0, uv.y);
		aa *= 2.0;
		col = ecp_srgb(0.36, 0.6, 0.82);
		col = mix(col, ecp_srgb(0.86, 0.7, 0.36), ecp_inked(p.y - 0.19, aa));
		float d = ecp_sd_ell(p, vec2(0.98, 0.52), vec2(0.46, 0.17));
		d = min(d, ecp_sd_ell(p, vec2(1.3, 0.56), vec2(0.22, 0.2)));
		d = min(d, ecp_sd_ell(p, vec2(0.66, 0.52), vec2(0.2, 0.17)));
		d = min(d, ecp_sd_seg(p, vec2(1.42, 0.6), vec2(1.62, 0.52)) - 0.085);
		d = min(d, ecp_sd_seg(p, vec2(1.62, 0.52), vec2(1.75, 0.42)) - 0.052);
		d = min(d, ecp_sd_seg(p, vec2(1.3, 0.42), vec2(1.52, 0.28)) - 0.035);
		d = min(d, ecp_sd_seg(p, vec2(1.52, 0.28), vec2(1.68, 0.26)) - 0.022);
		d = min(d, ecp_sd_seg(p, vec2(1.22, 0.4), vec2(1.4, 0.23)) - 0.035);
		d = min(d, ecp_sd_seg(p, vec2(1.4, 0.23), vec2(1.55, 0.2)) - 0.022);
		d = min(d, ecp_sd_seg(p, vec2(0.62, 0.42), vec2(0.4, 0.31)) - 0.04);
		d = min(d, ecp_sd_seg(p, vec2(0.4, 0.31), vec2(0.24, 0.26)) - 0.022);
		d = min(d, ecp_sd_seg(p, vec2(0.72, 0.4), vec2(0.52, 0.25)) - 0.04);
		d = min(d, ecp_sd_seg(p, vec2(0.52, 0.25), vec2(0.36, 0.2)) - 0.022);
		d = min(d, min(ecp_sd_seg(p, vec2(0.5, 0.6), vec2(0.34, 0.76)), ecp_sd_seg(p, vec2(0.34, 0.76), vec2(0.23, 0.66))) - 0.013);
		float dap = smoothstep(0.35, 0.6, sin(p.x * 31.0 + sin(p.y * 17.0) * 2.0) * sin(p.y * 27.0 + p.x * 5.0));
		col = mix(col, mix(ecp_srgb(0.58, 0.28, 0.13), ecp_srgb(0.95, 0.92, 0.82), dap * ecp_inked(d + 0.035, aa)), ecp_inked(d, aa));
		float horn = max(abs(length(p - vec2(1.63, 0.73)) - 0.13) - 0.015, 1.63 - p.x);
		col = mix(col, ecp_srgb(0.95, 0.9, 0.7), ecp_inked(horn, aa));
		col = mix(col, vec3(0.01), ecp_inked(length(p - vec2(1.66, 0.52)) - 0.014, aa));
		// (the leaper: over its back, hands on it)
		float m = ecp_sd_seg(p, vec2(1.0, 0.79), vec2(1.14, 0.84)) - 0.04;
		m = min(m, ecp_sd_seg(p, vec2(1.0, 0.79), vec2(0.8, 0.83)) - 0.028);
		m = min(m, ecp_sd_seg(p, vec2(1.0, 0.77), vec2(0.8, 0.73)) - 0.028);
		m = min(m, ecp_sd_seg(p, vec2(1.14, 0.84), vec2(1.22, 0.72)) - 0.02);
		m = min(m, length(p - vec2(1.21, 0.86)) - 0.038);
		col = mix(col, ecp_srgb(0.62, 0.2, 0.1), ecp_inked(m, aa));
		col = mix(col, vec3(0.015), ecp_inked(ecp_sd_seg(p, vec2(1.23, 0.89), vec2(1.3, 0.8)) - 0.014, aa));
		// (the one behind it: standing, arms out)
		float w = ecp_sd_seg(p, vec2(0.13, 0.36), vec2(0.13, 0.62)) - 0.045;
		w = min(w, ecp_sd_seg(p, vec2(0.11, 0.36), vec2(0.09, 0.17)) - 0.028);
		w = min(w, ecp_sd_seg(p, vec2(0.15, 0.36), vec2(0.18, 0.17)) - 0.028);
		w = min(w, ecp_sd_seg(p, vec2(0.14, 0.58), vec2(0.3, 0.68)) - 0.02);
		w = min(w, length(p - vec2(0.13, 0.72)) - 0.045);
		col = mix(col, ecp_srgb(0.96, 0.93, 0.85), ecp_inked(w, aa));
		col = mix(col, ecp_srgb(0.2, 0.42, 0.75), ecp_inked(max(abs(p.y - 0.36) - 0.045, abs(p.x - 0.13) - 0.05), aa));
		col = mix(col, vec3(0.015), ecp_inked(ecp_sd_seg(p, vec2(0.1, 0.765), vec2(0.07, 0.6)) - 0.018, aa));
		// (its borders: blocks of colour in a row)
		float edge = max(ecp_inked(p.y - 0.15, aa) * ecp_inked(0.09 - p.y, aa), ecp_inked(0.85 - p.y, aa) * ecp_inked(p.y - 0.91, aa));
		float kk = mod(floor(p.x * 14.0), 3.0);
		col = mix(col, kk < 0.5 ? ecp_srgb(0.86, 0.6, 0.2) : (kk < 1.5 ? ecp_srgb(0.16, 0.3, 0.6) : ecp_srgb(0.93, 0.9, 0.8)), edge);
		ecp_framed(col, p, vec2(2.0, 1.0), aa);
	} else if (id == 3) {
		// Lilies (2 x 1): white flowers on red, green stems.
		vec2 p = vec2(uv.x * 2.0, uv.y);
		aa *= 2.0;
		col = ecp_srgb(0.6, 0.12, 0.09);
		float cell = floor(p.x / 0.4);
		float h1 = ecp_hash(vec3(cell, 3.0, 9.0));
		vec2 q = vec2(p.x - (cell + 0.5) * 0.4, p.y);
		float lean = (h1 - 0.5) * 0.08;
		float top = 0.62 + 0.14 * h1;
		float stem = ecp_sd_seg(q, vec2(0.0, 0.1), vec2(lean, top)) - 0.008;
		stem = min(stem, ecp_sd_seg(q, vec2(lean * 0.4, 0.38), vec2(0.1, 0.5)) - 0.006);
		stem = min(stem, ecp_sd_seg(q, vec2(lean * 0.3, 0.27), vec2(-0.1, 0.4 + 0.06 * h1)) - 0.006);
		float leaf = min(ecp_sd_ell(q, vec2(0.05, 0.2), vec2(0.014, 0.1)), ecp_sd_ell(q, vec2(-0.06, 0.18), vec2(0.014, 0.085)));
		col = mix(col, ecp_srgb(0.3, 0.5, 0.22), max(ecp_inked(stem, aa), ecp_inked(leaf, aa)));
		float fl = max(max(ecp_lily(q - vec2(lean, top), aa), ecp_lily(q - vec2(0.1, 0.5), aa)), ecp_lily(q - vec2(-0.1, 0.4 + 0.06 * h1), aa));
		col = mix(col, ecp_srgb(0.97, 0.95, 0.88), clamp(fl, 0.0, 1.0));
		col = mix(col, ecp_srgb(0.95, 0.6, 0.12), clamp(fl - 1.0, 0.0, 1.0));
		float gy = 0.13 + 0.02 * sin(p.x * 16.0);
		col = mix(col, ecp_srgb(0.85, 0.66, 0.32), ecp_inked(p.y - gy, aa));
		ecp_framed(col, p, vec2(2.0, 1.0), aa);
	} else if (id == 4) {
		// Figure-of-eight shields over a band of spirals (2 x 1).
		vec2 p = vec2(uv.x * 2.0, uv.y);
		aa *= 2.0;
		col = ecp_srgb(0.87, 0.67, 0.3);
		float bv = (p.y - 0.4) / 0.2;
		if (bv > 0.0 && bv < 1.0) {
			col = mix(ecp_srgb(0.94, 0.91, 0.82), ecp_srgb(0.16, 0.34, 0.66), ecp_spiral(vec2(fract(p.x / 0.2) - 0.5, bv - 0.5) * 2.0));
			col = mix(col, ecp_srgb(0.1, 0.07, 0.06), ecp_inked(min(bv, 1.0 - bv) * 0.2 - 0.012, aa));
		}
		vec2 q = vec2(p.x - (floor(p.x / 0.6667) + 0.5) * 0.6667, p.y);
		float d = min(length(q - vec2(0.0, 0.68)) - 0.15, length(q - vec2(0.0, 0.37)) - 0.19);
		float dap = smoothstep(0.3, 0.55, sin(p.x * 37.0 + sin(p.y * 23.0) * 2.0) * sin(p.y * 31.0 + p.x * 7.0));
		vec3 hide = mix(ecp_srgb(0.95, 0.92, 0.84), ecp_srgb(0.2, 0.13, 0.1), dap * ecp_inked(d + 0.03, aa));
		hide = mix(hide, ecp_srgb(0.86, 0.6, 0.2), ecp_inked(abs(q.x) - 0.018, aa));
		col = mix(col, hide, ecp_inked(d, aa));
		col = mix(col, ecp_srgb(0.1, 0.07, 0.06), ecp_inked(abs(d) - 0.01, aa));
		ecp_framed(col, p, vec2(2.0, 1.0), aa);
	} else if (id == 5) {
		// A banner (1 x 2): the double axe in gold on red, a gold border.
		vec2 p = vec2(uv.x, uv.y * 2.0);
		col = ecp_srgb(0.58, 0.07, 0.06) * (0.9 + 0.2 * sin(uv.x * 9.0 + uv.y * 3.0));
		float e = min(min(p.x, 1.0 - p.x), min(p.y, 2.0 - p.y));
		float g = ecp_inked(abs(e - 0.075) - 0.028, aa);
		vec2 q = p - vec2(0.5, 1.32);
		float axe = ecp_sd_seg(p, vec2(0.5, 0.52), vec2(0.5, 1.68)) - 0.028;
		float blade = max(max(length(q) - 0.36, abs(q.y) - 0.05 - 0.62 * abs(q.x)), 0.03 - abs(q.x));
		axe = min(axe, blade);
		axe = min(axe, length(p - vec2(0.5, 1.7)) - 0.05);
		g = max(g, ecp_inked(axe, aa));
		// (under it: a pair of horns)
		vec2 hq = vec2(abs(p.x - 0.5), p.y - 0.3);
		float hn = max(abs(length(hq - vec2(0.0, 0.2)) - 0.2) - 0.03, hq.y - 0.16);
		hn = max(hn, 0.06 - hq.x);
		hn = min(hn, max(abs(hq.y) - 0.03, hq.x - 0.2));
		g = max(g, ecp_inked(hn, aa));
		g = max(g, ecp_inked(abs(fract(p.x * 9.0) - 0.5) * 0.11 - 0.02, aa) * ecp_inked(p.y - 0.045, aa));   // (its fringe)
		gilt = g;
		col = mix(col, t_gilt, g);
	} else if (id == 6) {
		// A floor's medallion (1 x 1): a star in rings of spirals and dots, lapis round it.
		vec2 q = uv - 0.5;
		float r = length(q);
		float a = atan(q.y, q.x);
		col = ecp_srgb(0.12, 0.24, 0.5);
		float e = min(min(uv.x, 1.0 - uv.x), min(uv.y, 1.0 - uv.y));
		col = mix(col, ecp_srgb(0.55, 0.12, 0.08), ecp_inked(e - 0.035, aa));
		col = mix(col, ecp_srgb(0.93, 0.9, 0.8), ecp_inked(abs(e - 0.045) - 0.006, aa));
		vec2 cq = abs(q) - 0.41;
		col = mix(col, ecp_srgb(0.93, 0.9, 0.8), ecp_inked(length(cq) - 0.04, aa));
		col = mix(col, ecp_srgb(0.86, 0.6, 0.2), ecp_inked(length(cq) - 0.02, aa));
		if (r < 0.46) {
			col = ecp_srgb(0.55, 0.12, 0.08);
			float dots = length(vec2((fract(a / 6.2831853 * 24.0) - 0.5) * r * 0.2618, r - 0.43)) - 0.012;
			col = mix(col, ecp_srgb(0.93, 0.9, 0.8), ecp_inked(dots, aa));
		}
		if (r < 0.4) {
			float t = (r - 0.29) / 0.11;
			col = mix(ecp_srgb(0.94, 0.91, 0.82), ecp_srgb(0.16, 0.34, 0.66), ecp_spiral(vec2(fract(a / 6.2831853 * 18.0) - 0.5, t - 0.5) * 2.0) * step(0.0, t));
			col = mix(col, ecp_srgb(0.1, 0.07, 0.06), ecp_inked(abs(r - 0.4) - 0.004, aa));
		}
		if (r < 0.29) {
			col = ecp_srgb(0.14, 0.28, 0.56);
			col = mix(col, ecp_srgb(0.1, 0.07, 0.06), ecp_inked(abs(r - 0.29) - 0.004, aa));
			float sa = abs(fract(a / 6.2831853 * 8.0 + 0.5) - 0.5) * 2.0;    // (0 on a ray of the star .. 1 between two)
			float big = step(0.5, fract(a / 6.2831853 * 4.0 + 0.25));
			float reach = mix(0.27, 0.17, big);
			float star = r - 1.0 / mix(1.0 / reach, 1.0 / 0.07, sa);
			float side = step(0.5, fract(a / 6.2831853 * 8.0));
			float st = ecp_inked(star, aa);
			gilt = st * (1.0 - side);
			col = mix(col, mix(t_gilt, ecp_srgb(0.95, 0.93, 0.85), side), st);
			col = mix(col, ecp_srgb(0.55, 0.12, 0.08), ecp_inked(r - 0.035, aa));
			gilt *= 1.0 - ecp_inked(r - 0.035, aa);
		}
	} else if (id == 7) {
		// An awning's cloth: stripes.
		float k = mod(floor(uv.x * 9.0), 2.0);
		col = mix(ecp_srgb(0.6, 0.1, 0.07), ecp_srgb(0.93, 0.88, 0.74), k);
		col = mix(col, ecp_srgb(0.16, 0.34, 0.66), ecp_inked(abs(fract(uv.x * 9.0) - 0.5) - 0.06, aa * 9.0) * k);
		col *= 0.88 + 0.12 * sin(uv.y * 14.0);
	} else if (id == 8) {
		// An awning's cloth in the empire's colours: broad stripes of its accent on pale, a thin line between.
		float k = mod(floor(uv.x * 7.0), 2.0);
		col = mix(EC_PIC_RED * 1.15, EC_PIC_PALE * 0.95, k);
		col = mix(col, EC_PIC_TRIM, ecp_inked(abs(fract(uv.x * 7.0) - 0.5) - 0.07, aa * 7.0) * k);
		col *= 0.86 + 0.14 * sin(uv.y * 13.0);
	} else if (id == 9) {
		// A pebble floor's roundel (1 x 1) in the empire's colours: a star of sixteen rays in rings, a running
		// wave round it, a square border.
		vec2 q = uv - 0.5;
		float r = length(q);
		float a = atan(q.y, q.x) / 6.2831853;
		vec3 pale = EC_PIC_PALE, acc = EC_PIC_RED, trim = EC_PIC_TRIM, dark = EC_PIC_DARK * 3.0;
		col = pale * 0.92;
		float e = min(min(uv.x, 1.0 - uv.x), min(uv.y, 1.0 - uv.y));
		col = mix(col, acc, ecp_inked(abs(e - 0.035) - 0.016, aa));
		col = mix(col, dark, ecp_inked(abs(e - 0.065) - 0.004, aa));
		vec2 cq = abs(q) - 0.4;
		col = mix(col, trim, ecp_inked(length(cq) - 0.035, aa) * step(0.47, r));
		if (r < 0.46) {
			col = acc;
			float t = (r - 0.36) / 0.1;
			if (t > 0.0) {
				col = mix(pale, acc, ecp_wave(a * 20.0, t, aa * 10.0));
			}
			col = mix(col, dark, ecp_inked(abs(r - 0.46) - 0.005, aa));
			col = mix(col, dark, ecp_inked(abs(r - 0.36) - 0.004, aa));
		}
		if (r < 0.36) {
			col = pale;
			float sa = abs(fract(a * 16.0 + 0.5) - 0.5) * 2.0;
			float big = step(0.5, fract(a * 8.0 + 0.25));
			float reach = mix(0.33, 0.23, big);
			float star = r - 1.0 / mix(1.0 / reach, 1.0 / 0.09, sa);
			col = mix(col, mix(acc, trim, big), ecp_inked(star, aa));
			col = mix(col, trim, ecp_inked(r - 0.07, aa));
			col = mix(col, dark, ecp_inked(abs(r - 0.07) - 0.004, aa));
			col = mix(col, acc, ecp_inked(r - 0.035, aa));
		}
		float peb = ecp_hash(vec3(floor(uv * 90.0), 2.0));   // (its pebbles: each a little its own)
		col *= 0.86 + 0.22 * peb;
	}
	return vec4(col, gilt);
}
