// The title screen's backdrop (Synthwave): a banded sun going down behind wireframe mountains and a palace city, over a
// glossy grid that runs towards you - one full-screen pass, everything drawn from the pixel's place. x: heights of the
// screen from its middle, y: 0 its top .. 1 its bottom; the horizon at HZ.
shader_type canvas_item;
render_mode unshaded;

uniform float aspect = 1.7778;
uniform float px = 0.00093;      // (a pixel, in the screen's heights)
uniform float flight = 0.0;      // (1: the land, its mountains and cities are real ones - title_flight.gd; only the sky drawn here)
uniform float pan = 0.0;         // (the sky's shift as the flight turns, in heights)

const float HZ = 0.66;
const vec3 PINK = vec3(1.0, 0.2, 0.7);
const vec3 CYAN = vec3(0.3, 0.9, 1.0);
const vec3 AMBER = vec3(1.0, 0.62, 0.22);
const vec2 SUN = vec2(0.0, 0.575);
const float SUN_R = 0.205;

float h1(float n) {
	return fract(sin(n * 127.1 + 11.7) * 43758.547);
}

float h2(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), f.x), f.y);
}

float fbm(vec2 p) {
	float a = 0.5;
	float s = 0.0;
	for (int i = 0; i < 4; i++) {
		s += a * vn(p);
		p = mat2(vec2(1.6, 1.2), vec2(-1.2, 1.6)) * p + 3.1;
		a *= 0.5;
	}
	return s;
}

float seg(vec2 p, vec2 a, vec2 b) {
	vec2 d = b - a;
	return length(p - a - d * clamp(dot(p - a, d) / dot(d, d), 0.0, 1.0));
}

// A line `d` off: its bright core and its glow.
float neon(float d, float w, float glow) {
	return smoothstep(w + px, w - px * 0.3, d) + glow * exp(-d / (w * 4.5 + px * 2.0));
}

// Three layers of stars, the near ones brighter and drifting faster; the brightest with a cross of light.
vec3 stars(vec2 p, float t) {
	vec3 c = vec3(0.0);
	for (int l = 0; l < 3; l++) {
		float s = 26.0 - float(l) * 7.0;
		vec2 q = p * s + vec2(t * (0.05 + 0.05 * float(l)), float(l) * 17.3);
		vec2 id = floor(q);
		float r = h2(id + float(l) * 3.7);
		if (r > 0.6) {
			vec2 o = fract(q) - 0.5 - (vec2(h2(id + 5.1), h2(id + 9.7)) - 0.5) * 0.7;
			float m = pow((r - 0.6) / 0.4, 3.0);
			float d = length(o) / s;
			float tw = 0.75 + 0.25 * sin(t * (1.0 + r * 2.0) + r * 60.0);
			vec3 tint = mix(vec3(0.7, 0.85, 1.0), vec3(1.0, 0.75, 0.9), h2(id + 2.2));
			float b = exp(-d / (px * (0.75 + m)));
			b += m * 0.22 * exp(-d / (px * 6.0));
			b += smoothstep(0.7, 1.0, m) * 0.5 * (exp(-abs(o.x) / s / (px * 0.7)) * exp(-abs(o.y) / s / (px * 7.0)) + exp(-abs(o.y) / s / (px * 0.7)) * exp(-abs(o.x) / s / (px * 7.0)));
			c += tint * b * (0.35 + m) * tw;
		}
	}
	return c;
}

// The sun: gold at its crown to magenta, cut by bars that widen to its foot and sink; `soft` its edges' blur. rgb, a its cover.
vec4 sun(vec2 p, float t, float soft) {
	vec2 q = p - SUN;
	float d = length(q);
	float v = (q.y + SUN_R) / (2.0 * SUN_R);
	vec3 c = mix(vec3(1.0, 0.95, 0.5), vec3(1.0, 0.55, 0.22), smoothstep(0.0, 0.5, v));
	c = mix(c, vec3(1.0, 0.16, 0.58), smoothstep(0.42, 0.95, v));
	c *= 1.0 + 0.07 * (fbm(q * 14.0 + vec2(0.0, -t * 0.05)) - 0.5);
	c += vec3(0.35, 0.2, 0.1) * smoothstep(SUN_R * 0.86, SUN_R, d);          // (a brighter limb)
	float f = fract((v - 0.42) * 8.0 - t * 0.09);
	float w = mix(0.05, 0.56, smoothstep(0.42, 1.0, v));
	float e = (px + soft) * 8.0 / (2.0 * SUN_R);
	float bar = smoothstep(0.42, 0.47, v) * smoothstep(0.0, e, f) * (1.0 - smoothstep(w - e, w + e, f));
	float a = smoothstep(SUN_R + px + soft, SUN_R - px - soft, d) * (1.0 - bar);
	return vec4(c, a);
}

// Row `j` (0 the front) of the mountains: vertex `k`'s place.
vec2 peak(float k, float j) {
	float side = smoothstep(0.12, 0.85, abs(k * 0.062));
	float big = 0.45 + 0.55 * h1(floor(k * 0.5) * 3.3 + sign(k) * 7.0);
	float hgt = (0.018 + 0.17 * side * big) * mix(0.16, 1.0, pow(j / 5.0, 0.85)) * (0.62 + 0.6 * h1(k * 7.7 + j * 31.0));
	return vec2((k + (h1(k * 3.1 + j * 13.0) - 0.5) * 0.5) * 0.062 * mix(1.12, 1.0, j / 5.0), HZ - hgt);
}

vec4 mountains(vec2 p) {
	vec4 o = vec4(0.0);
	float kf = p.x / 0.062;
	vec3 lines = vec3(0.0);
	for (int jj = 0; jj < 6; jj++) {
		float j = float(jj);
		float k = floor(kf / mix(1.12, 1.0, j / 5.0));
		float top = 9.0;
		float d = 9.0;
		float slope = 0.0;
		float up = 9.0;
		for (int i = -1; i <= 1; i++) {
			vec2 a = peak(k + float(i), j);
			vec2 b = peak(k + float(i) + 1.0, j);
			if (p.x >= a.x && p.x < b.x) {
				top = mix(a.y, b.y, (p.x - a.x) / (b.x - a.x));
				slope = (b.y - a.y) / (b.x - a.x);
			}
			d = min(d, seg(p, a, b));
			if (jj < 5) {   // (up to the row behind: its rib, and the face's diagonal)
				up = min(up, seg(p, a, peak(k + float(i), j + 1.0)));
				up = min(up, seg(p, a, peak(k + float(i) + 1.0, j + 1.0)) + px * 0.4);
			}
		}
		float far = j / 5.0;
		vec3 tint = mix(PINK, mix(vec3(0.55, 0.35, 1.0), CYAN, 0.45), far);
		float cut = smoothstep(-px, px, p.y - top);
		if (o.a < 1.0) {
			lines += tint * neon(d, px * mix(0.75, 0.55, far), 0.22) * mix(0.95, 0.6, far) * (1.0 - o.a);
			if (jj < 5) {
				float behind = smoothstep(0.0, px * 2.0, top - p.y);
				lines += mix(tint, CYAN, 0.2) * neon(up, px * 0.45, 0.1) * 0.42 * behind * (1.0 - o.a) * step(peak(k, 5.0).y - 0.02, p.y);
			}
			float lit = clamp(0.5 - slope * sign(p.x) * 0.35, 0.0, 1.0);
			lit = mix(lit, 0.45, smoothstep(0.0, 0.035, p.y - top));        // (faces to the sun warmer)
			vec3 face = mix(vec3(0.03, 0.008, 0.075), vec3(0.17, 0.035, 0.2), lit) * mix(0.75, 1.15, far);
			face = mix(face, vec3(0.42, 0.08, 0.36), 0.5 * smoothstep(0.05, 0.0, HZ - p.y));      // (haze at their foot)
			o.rgb += face * cut * (1.0 - o.a);
			o.a += cut * (1.0 - o.a);
		}
	}
	float in_range = smoothstep(HZ - 0.26, HZ - 0.2, p.y);
	o.rgb += lines * in_range;
	return vec4(o.rgb, max(o.a, clamp(max(lines.r, lines.b) * in_range, 0.0, 1.0)));
}

// The palace city on the horizon: stepped blocks, lit windows, horns on the tallest roofs. rgb, a its cover.
vec4 city(vec2 p) {
	float ax = abs(p.x);
	float env = smoothstep(0.2, 0.3, ax) * (1.0 - smoothstep(0.52, 0.72, ax));
	float up = HZ - p.y;
	if (env <= 0.0 || up > 0.075) {
		return vec4(0.0);
	}
	vec4 o = vec4(0.0);
	for (int l = 0; l < 2; l++) {
		float w = l == 0 ? 0.021 : 0.034;
		float k = floor(p.x / w + float(l) * 0.4);
		float f = fract(p.x / w + float(l) * 0.4);
		float r = h1(k * 5.3 + float(l) * 40.0);
		float hgt = env * (l == 0 ? 0.008 + 0.018 * r : 0.014 + 0.036 * r * r);
		float in_step = min(f, 1.0 - f);
		hgt *= in_step < 0.16 ? 0.62 : 1.0;                       // (each block stepped in)
		float roof = 0.0;
		if (l == 1 && r > 0.6) {                                  // (the horns)
			float hx = abs(f - 0.5) * w;
			roof = step(0.0022, hx) * step(hx, 0.0062) * step(up, hgt + (hx - 0.0012) * 1.5);
		}
		float a = max(smoothstep(px, -px * 0.2, up - hgt), roof);
		vec2 win = vec2(p.x / 0.0042, up / 0.0062);
		vec2 wf = fract(win);
		float lit = step(0.58, h2(floor(win) + float(l) * 9.0)) * step(0.25, wf.x) * step(wf.x, 0.75) * step(0.3, wf.y) * step(wf.y, 0.75);
		lit *= step(up, hgt - 0.003) * step(0.16, in_step);
		vec3 c = mix(vec3(0.035, 0.008, 0.07), vec3(0.09, 0.018, 0.12), float(l));
		c += mix(AMBER, CYAN, step(0.93, h2(floor(win) + 3.3))) * lit * 0.95;
		c += PINK * 0.5 * smoothstep(px * 1.6, 0.0, abs(up - hgt)) * env;       // (its roofs' edges catching the light)
		o.rgb += c * a * (1.0 - o.a);
		o.a += a * (1.0 - o.a);
	}
	return o;
}

vec3 sky(vec2 p, float t) {
	float v = clamp(p.y / HZ, 0.0, 1.0);
	vec3 c = mix(vec3(0.008, 0.006, 0.035), vec3(0.055, 0.015, 0.14), smoothstep(0.0, 0.65, v));
	c = mix(c, vec3(0.36, 0.05, 0.32), smoothstep(0.6, 1.0, v) * 0.85);
	// clouds of gas across it: violet, a vein of teal
	vec2 q = mat2(vec2(0.88, 0.47), vec2(-0.47, 0.88)) * p;
	float n = fbm(q * vec2(2.0, 3.6) + vec2(t * 0.006, 1.7));
	float n2 = fbm(q * vec2(4.2, 6.5) + vec2(-t * 0.009, 7.1) + n * 1.5);
	float band = exp(-pow((q.y - 0.1 - 0.14 * sin(q.x * 1.6)) / 0.24, 2.0));
	float gas = smoothstep(0.32, 0.85, n * 0.65 + n2 * 0.5);
	c += mix(vec3(0.4, 0.08, 0.62), vec3(0.05, 0.36, 0.6), smoothstep(0.35, 0.7, n2)) * gas * band * 0.5;
	c += stars(p, t) * (1.0 - 0.85 * smoothstep(0.55, 1.0, v));
	// a shooting star, now and then
	float ep = floor(t / 7.0);
	float st = fract(t / 7.0) * 7.0;
	if (st < 1.1) {
		vec2 a = vec2((h1(ep) - 0.5) * 1.5, 0.04 + 0.22 * h1(ep + 0.5));
		vec2 dir = normalize(vec2(h1(ep + 0.3) > 0.5 ? 1.0 : -1.0, 0.36));
		vec2 hd = a + dir * st * 0.55;
		float along = dot(hd - p, dir);
		float off = abs(dot(p - hd, vec2(-dir.y, dir.x)));
		c += vec3(0.8, 0.95, 1.0) * step(0.0, along) * exp(-along / 0.07) * exp(-off / (px * 1.3)) * sin(PI * st / 1.1);
	}
	return c;
}

void fragment() {
	vec2 p = vec2((UV.x - 0.5) * aspect - pan, UV.y);
	float t = TIME;
	float breathe = 0.93 + 0.07 * sin(t * 0.7);
	vec3 c;
	float ds = length(p - SUN);
	if (p.y < HZ || flight > 0.5) {
		c = sky(p, t);
		// the sun's light through the air
		c += vec3(1.0, 0.3, 0.55) * 0.42 * breathe * exp(-max(ds - SUN_R, 0.0) / 0.075);
		c += vec3(0.75, 0.2, 0.75) * 0.17 * exp(-max(ds - SUN_R, 0.0) / 0.26);
		// rings of an old chart about it: ticks round one, a wanderer on the other
		vec2 q = p - SUN;
		float ang = atan(q.y, q.x);
		float r1 = abs(ds - 0.262);
		float tick = smoothstep(0.42, 0.5, abs(fract((ang + t * 0.02) * 36.0 / TAU * 2.0) - 0.5));
		c += CYAN * 0.32 * neon(r1, px * 0.4, 0.15);
		c += CYAN * 0.5 * tick * smoothstep(px, -px, abs(ds - 0.27) - 0.0045);
		float r2 = abs(ds - 0.335);
		float gap = smoothstep(0.15, 0.4, abs(fract(ang * 1.5 / TAU * 2.0 - t * 0.012) - 0.5) * 2.0);
		c += PINK * 0.4 * gap * neon(r2, px * 0.45, 0.2);
		vec2 wp = SUN + 0.335 * vec2(cos(-0.75 - t * 0.02), sin(-0.75 - t * 0.02));
		float dw = length(p - wp);
		c += mix(CYAN, vec3(1.0), 0.6) * (smoothstep(0.0055, 0.0055 - px * 1.5, dw) + 0.35 * exp(-dw / 0.009));
		vec4 s = sun(p, t, 0.0);
		c = mix(c, s.rgb, s.a);
		if (flight < 0.5) {
			vec4 m = mountains(p);
			c = mix(c, m.rgb, m.a);
			vec4 b = city(p);
			c = mix(c, b.rgb, b.a);
		}
		c += mix(PINK, AMBER, 0.25) * 0.36 * exp(-abs(HZ - p.y) / 0.022);         // (mist along the horizon)
	} else {
		// The ground: black glass under a grid of light.
		float dy = p.y - HZ;
		float z = 0.11 / max(dy, 0.0004);                   // (how far off)
		vec2 g = vec2(p.x * z * 8.2, z * 3.2 + t * 0.75);
		vec2 fw = vec2(8.2 * z * px, 3.2 * z / max(dy, 0.0004) * px);
		vec2 dl = abs(fract(g - 0.5) - 0.5);
		vec2 core = smoothstep(fw * 1.5 + 0.010, fw * 0.25 + 0.004, dl) * clamp(0.35 / (fw + 0.0001), 0.0, 1.0);
		vec2 halo = exp(-dl / (0.045 + fw * 1.5)) * clamp(0.3 / (fw + 0.0001), 0.0, 1.0);
		vec3 floor_c = mix(vec3(0.17, 0.025, 0.2), vec3(0.012, 0.004, 0.035), smoothstep(0.0, 0.25, dy));
		// what it mirrors: the sun drawn long and rippling, the glow about it, the mountains' dark
		float rip = (vn(vec2(p.x * 9.0, z * 7.0 + t * 1.2)) - 0.5) * (0.018 + dy * 0.11);
		vec2 mp = vec2(p.x + rip, HZ - dy * 0.92 + rip * 0.35);
		vec4 s = sun(mp, t, 0.004 + dy * 0.03);
		float fade = exp(-dy / 0.16);
		float dm = length(mp - SUN);
		vec3 refl = s.rgb * s.a * 0.62 + vec3(1.0, 0.25, 0.6) * 0.2 * exp(-max(dm - SUN_R, 0.0) / 0.1);
		c = floor_c + refl * fade * breathe;
		vec3 gc = mix(PINK, vec3(1.0, 0.5, 0.88), 0.35);
		float near = smoothstep(0.0, 0.05, dy);
		c += gc * (max(core.x, core.y) * 0.85 + (halo.x + halo.y) * 0.2) * mix(0.35, 1.0, near);
		// sparks of light running down some of its lines, and a brighter knot where lines cross
		float li = floor(g.x + 0.5);
		float run = fract(z * 0.16 + t * (0.16 + 0.12 * h1(li)) + h1(li + 4.0));
		c += CYAN * step(0.62, h1(li * 1.7 + 2.0)) * smoothstep(0.86, 1.0, run) * (core.x + halo.x * 0.5) * near;
		c += vec3(1.0, 0.8, 0.95) * halo.x * halo.x * halo.y * halo.y * 0.7 * near;
		c += mix(PINK, AMBER, 0.25) * 0.42 * exp(-dy / 0.016);
	}
	// The horizon itself: a line of light, hottest under the sun.
	float hd = abs(p.y - HZ);
	c += mix(vec3(1.0, 0.45, 0.8), vec3(1.0, 0.9, 0.95), exp(-abs(p.x) / 0.35)) * (exp(-hd / (px * 1.1)) * 0.9 + 0.22 * exp(-hd / 0.007));
	// Darker to the corners, a shade behind the menu; no steps in the dark (a grain under what shows).
	vec2 e = (UV - 0.5) * vec2(1.0, 0.9);
	c *= 1.0 - 0.75 * dot(e, e);
	c += (h2(FRAGCOORD.xy * 0.37 + fract(t)) - 0.5) / 200.0;
	COLOR = vec4(c, 1.0);
}
