// A planet's clouds with depth (PlanetLook layer 1, since 2026-12-22 - a flat shell before): heaped clouds in a slab of
// air round the world, marched through a pixel at a time - flat bases, billowing tops that catch the sun, their own
// shadow inside them, silver edges towards the sun, haze over the far ones; you fly up into them and out over them.
// The weather's (PlanetWeather's cells) thickens them to one dark sheet, its rain and snow hanging under it in curtains,
// lightning flickering inside a storm. A cyclone's spiral and a twister's dark patch as clouds.gdshader draws them.
// Drawn on the slab's far side (cull_front, no depth test), cut by the depth buffer: right from under, inside and over.
// Everything in its own frame, the layer's radius the unit.
shader_type spatial;
render_mode unshaded, cull_front, depth_test_disabled, depth_draw_never, blend_premul_alpha, fog_disabled, shadows_disabled;
#ifndef GAME_TIME_DECL
#define GAME_TIME_DECL
global uniform float game_time;
#endif

global uniform float amb_cloud_t;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform float cover = 0.5;
uniform float scale = 2.2;
uniform float seed = 0.0;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 air : source_color = vec4(0.45, 0.7, 1.0, 1.0);   // (its atmosphere's colour: the haze, the shade's light)
uniform sampler3D noise_tex : filter_linear, repeat_enable;
uniform float speed = 1.0;
uniform vec3 stretch = vec3(0.55, 1.0, 0.55);
uniform float soft = 0.14;
uniform float opacity = 0.92;
uniform float weather_k = 1.0;
uniform float storm_dark = 0.65;
uniform vec4 cell_a[8];
uniform vec4 cell_b[8];             // (strength, wet, snow, storm - 2: the cyclone)
uniform vec4 cyc_a = vec4(0.0, 1.0, 0.0, 0.0);
uniform vec4 cyc_b = vec4(0.0);
uniform vec4 twist[2];
uniform float twist_r = 0.08;
uniform float r_lo = 0.975;         // the slab: its bottom and top (x the layer's radius)
uniform float r_hi = 1.065;
uniform float r_ground = 0.83;      // the ground's
uniform int steps = 16;

const float CYC_ARMS = 2.0;
const float CYC_TWIST = 2.6;
const float EXT = 95.0;             // how fast light dies in it (a unit of the layer's radius)

varying vec3 v_obj;
varying flat vec4 v_ck[8];          // (each cell's edges, their cosines - the same all over: worked out here, not at every pixel. 2: no cell)

void vertex() {
	for (int i = 0; i < 8; i++) {
		float w = cell_a[i].w;
		v_ck[i] = w > 0.0 && cell_b[i].x > 0.0 ? vec4(cos(w * 1.35), cos(w * 0.5), cos(w), cos(w * 0.45)) : vec4(2.0);
	}
	VERTEX *= r_hi * 1.004;         // (its facets outside the round slab)
	v_obj = VERTEX;
}

float h11(float x) { return fract(sin(x * 127.1) * 43758.5453); }

// Where a ray meets a ball round the world's middle: near, far (far < 0: it doesn't).
vec2 ball(vec3 o, vec3 d, float r) {
	float b = dot(o, d);
	float q = b * b - dot(o, o) + r * r;
	if (q < 0.0) return vec2(1e9, -1.0);
	q = sqrt(q);
	return vec2(-b - q, -b + q);
}

vec3 turn(vec3 p, float c, float s) { return vec3(c * p.x - s * p.z, p.y, s * p.x + c * p.z); }

// How thick the cloud is at q (turned with the drift), h up the slab (0..1), cv the cover there, full: a sheet's share.
// fine: 0 its rough shape alone, 1 its billows, 2 their small curls too (near ones)
float dens(vec3 q, float h, float cv, float full, float fine) {
	vec3 p = q * scale * stretch + vec3(seed * 0.013);
	float thr = mix(0.70, 0.33, cv);
	float n = textureLod(noise_tex, p, 0.0).r * 0.66;
	if (full <= 0.0 && n + 0.34 * 0.86 < thr + h * h * 0.2 + h * 0.03) return 0.0;   // (clear air whatever its grain: no more looked up)
	n += textureLod(noise_tex, p * 3.1 + 0.4, 0.0).r * 0.34;
	// (heaps: wide at the flat base, drawn in towards the top - the thicker the cloud, the taller)
	float up = smoothstep(0.0, 0.07, h) ;
	float d = n - thr - h * h * mix(0.2, 0.08, full) - h * 0.03;
	d = mix(d, 0.22 * (1.0 - smoothstep(0.55, 1.0, h + (n - 0.5) * 0.8)), full);
	if (d <= 0.0) return 0.0;
	if (fine > 0.0) {   // (its edges eaten into billows, more so higher up)
		float e = textureLod(noise_tex, p * 8.3 + 0.7, 0.0).r;
		float e2 = fine > 1.0 ? mix(0.5, textureLod(noise_tex, p * 23.0 + 0.2, 0.0).r, fine - 1.0) : 0.5;
		float bill = 1.0 - abs(e * 2.0 - 1.0);
		d -= ((1.0 - bill) * 0.05 + (1.0 - e2) * 0.045) * (0.6 + 0.6 * h) * (1.0 - full * 0.6);
	} else {
		d -= 0.035 * (1.0 - full * 0.6);
	}
	return clamp(d / soft * 1.9 / (1.0 + 7.0 * full * (1.0 - full)), 0.0, 1.0) * up;   // (a sheet's torn border let go softly, not cut out)
}

void fragment() {
	mat3 B = mat3(MODEL_MATRIX);
	float S = length(B[0]);                      // (metres a unit)
	vec3 ro = transpose(B) * (CAMERA_POSITION_WORLD - NODE_POSITION_WORLD) / (S * S);
	vec3 rd = normalize(v_obj - ro);
	float depth = texture(depth_tex, SCREEN_UV).r;
	vec4 vp = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	float scene_d = depth <= 0.0 ? 1e6 : length(vp.xyz / vp.w) / S;
	vec2 top = ball(ro, rd, r_hi);
	if (top.y <= 0.0) discard;
	vec2 low = ball(ro, rd, r_lo);
	vec2 gnd = ball(ro, rd, r_ground);
	float re = length(ro);
	float ta = max(top.x, 0.0);
	float tb = top.y;
	if (re < r_lo) {
		ta = low.y;                              // (from under: through its base, out of its top)
	} else if (low.y > 0.0 && low.x > 0.0) {
		tb = low.x;                              // (from over or inside: down to its base)
	}
	bool blocked = gnd.y > 0.0 && gnd.x > 0.0 && gnd.x < ta;
	// (the rain and snow this ray could meet: each cell's cone against the stretch of it under the clouds - a cell the
	// other side of the world is no more looked at. Exact: along the stretch the way to a cell is most at an end of it,
	// the height least at its nearest)
	int falls = 0;                               // (a bit a cell)
	float fr0 = 0.0;
	float fr1 = 0.0;
	if (re < r_hi) {
		fr0 = re < r_lo ? 0.0 : (low.x > 0.0 ? low.x : 1e6);
		fr1 = min(min(scene_d, gnd.y > 0.0 && gnd.x > 0.0 ? gnd.x : low.y), fr0 + 1.4);
		if (fr1 > fr0) {
			vec3 pa = ro + rd * fr0;
			vec3 pb = ro + rd * fr1;
			float rmin = length(ro + rd * clamp(-dot(ro, rd), fr0, fr1));
			for (int i = 0; i < 8; i++) {
				if (cell_b[i].y + cell_b[i].z > 0.0 && cell_b[i].w <= 1.5 && v_ck[i].z < 1.5
						&& max(dot(pa, cell_a[i].xyz), dot(pb, cell_a[i].xyz)) > min(v_ck[i].z, 0.0) * r_hi * 1.01 + max(v_ck[i].z, 0.0) * rmin * 0.9999 - 1e-5) {
					falls |= 1 << i;
				}
			}
		}
	}
	if (falls == 0 && (blocked || scene_d <= ta || ta >= 6.0)) discard;   // (the ground, a tree or a hull stands before the slab: only rain or snow could show)
	float under = 1.0 - smoothstep(r_lo, r_hi, re);
	vec3 eu = ro / re;
	// --- the weather where this ray goes through
	vec3 mp = ro + rd * mix(ta, min(tb, ta + 0.25), 0.4);
	vec3 up = normalize(mp);
	float wcov = 0.0;
	float wdark = 0.0;
	float boom = 0.0;
	bool wet = false;
	for (int i = 0; i < 8; i++) {
		vec4 ca = cell_a[i];
		if (v_ck[i].x > 1.5) continue;
		vec4 cb = cell_b[i];
		wet = wet || cb.y + cb.z > 0.05;
		if (cb.w > 1.5) continue;
		float c = dot(up, ca.xyz);
		if (c <= v_ck[i].x) continue;            // (out of its reach)
		float k = smoothstep(v_ck[i].x, v_ck[i].y, c);
		wcov = max(wcov, k * (0.35 + 0.65 * cb.x));
		wdark = max(wdark, k * cb.x * (0.55 + 0.45 * cb.w));
		if (cb.w > 0.3 && k > 0.0) {             // (sheet lightning: here and there in it, two quick flickers)
			float sl = floor(game_time / 1.7 + float(i) * 0.37);
			float f = fract(game_time / 1.7 + float(i) * 0.37) * 1.7;
			if (h11(sl + float(i) * 7.0) > 0.45) {
				vec3 off = vec3(h11(sl * 1.3), h11(sl * 2.1), h11(sl * 3.7)) - 0.5;
				vec3 at = normalize(ca.xyz + off * ca.w * 1.1);
				float near = exp(-pow(length(up - at) / max(ca.w * 0.22, 0.02), 2.0));
				boom += near * (exp(-f * 11.0) + 0.8 * exp(-abs(f - 0.22) * 22.0)) * cb.w * cb.x;
			}
		}
	}
	for (int i = 0; i < 2; i++) {
		float tk = twist[i].w > 0.0 ? smoothstep(cos(twist_r), cos(twist_r * 0.35), dot(up, twist[i].xyz)) * twist[i].w : 0.0;
		wcov = max(wcov, tk);
		wdark = max(wdark, tk * 1.25);
	}
	float full = smoothstep(0.5, 0.95, wcov * weather_k * 1.25);
	float cv = clamp(cover + wcov * weather_k * 0.75, 0.0, 1.0);
	// (a sheet's underside: dark rolls and paler rents in it)
	vec3 un = up * scale * vec3(0.7, 1.1, 0.7) + vec3(seed * 0.05 + game_time * 0.0008);
	float roll = textureLod(noise_tex, un, 0.0).r * 0.6 + textureLod(noise_tex, un * 2.7 + 0.3, 0.0).r * 0.4;
	roll = mix(1.0, smoothstep(0.2, 0.75, roll) * 1.1 + 0.32, full * under);
	float cyc_gap = 1.0;
	if (cyc_a.w > 0.0) {                         // (the cyclone: clouds.gdshader's, thinning or filling the slab)
		float x = acos(clamp(dot(up, cyc_a.xyz), -1.0, 1.0)) / cyc_a.w;
		if (x < 1.2) {
			vec3 mid = cyc_a.xyz;
			vec3 e1 = normalize(cross(abs(mid.y) < 0.99 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0), mid));
			vec3 e2 = cross(mid, e1);
			float th = atan(dot(up, e2), dot(up, e1));
			float ca2 = cyc_b.y * cyc_b.w;
			vec3 uq = up * cos(ca2) + cross(mid, up) * sin(ca2) + mid * dot(mid, up) * (1.0 - cos(ca2));
			float rn = textureLod(noise_tex, uq * 2.6 + vec3(seed * 0.021), 0.0).r - 0.5;
			float fn = textureLod(noise_tex, uq * 9.0 + vec3(seed * 0.017), 0.0).r - 0.5;
			float e = cyc_b.z / cyc_a.w;
			float xx = x * (1.0 + rn * 0.3);
			float ph = CYC_ARMS * (cyc_b.w * th + CYC_TWIST * log(max(xx, 0.02)) - cyc_b.y);
			float band = smoothstep(-0.25, 0.55, cos(ph) + rn * 1.1 + fn * 0.5);
			float band2 = smoothstep(0.45, 0.9, cos(ph * 2.0 + 1.3) + rn * 1.4 + fn * 0.6) * smoothstep(0.3, 0.55, xx) * 0.6;
			float core = 1.0 - smoothstep(0.2, 0.42, xx);
			float eye = 1.0 - smoothstep(e * 0.7, e * 1.2, x * (1.0 + fn * 0.12));
			float thick = max(core, max(band, band2) * (1.0 - smoothstep(0.55, 1.0, xx))) * (1.0 - eye);
			float in_k = (1.0 - smoothstep(0.82, 1.12, xx)) * min(1.0, cyc_b.x * 1.6);
			full = mix(full, smoothstep(0.2, 0.6, thick), in_k);
			cyc_gap = mix(1.0, smoothstep(0.08, 0.35, thick), in_k);
			wdark = mix(wdark, thick * 0.75, in_k);
		}
	}
	// --- the light: white by day, gold and rose at dawn and dusk (where you stand, under them; where they are, from over)
	// (from under, those far off share your daylight: the world's small, and the ones low over the horizon stand over its
	// night already - black against a bright sky)
	float sy = dot(eu, sun_dir);
	float sd = dot(up, sun_dir);
	sd = mix(sd, max(sd, sy), under * 0.8);
	float se = mix(sd, sy, under);
	float day = smoothstep(-0.12, 0.3, sd);
	float glow = exp(-pow((se - 0.03) / 0.14, 2.0));
	vec3 dusk = mix(vec3(1.0, 0.5, 0.2), vec3(0.95, 0.34, 0.42), smoothstep(0.1, -0.1, se));
	vec3 sunc = mix(vec3(1.0, 0.98, 0.94), dusk, glow) * max(day, glow * 0.7) * mix(1.32, 1.6, glow);
	vec3 sky = mix(mix(air.rgb, vec3(0.8, 0.86, 0.95), 0.55), dusk * vec3(0.55, 0.5, 0.75), glow * 0.92) * (0.05 + 0.95 * max(day, glow * 0.45));
	float mu = dot(rd, sun_dir);
	float phase = 0.72 + 0.9 * pow(max(mu, 0.0), 10.0) + 0.55 * pow(max(mu, 0.0), 60.0);   // (silver towards the sun)
	vec3 haze = mix(air.rgb, vec3(0.86, 0.91, 0.97), 0.6) * day * 0.95 * (1.0 - glow * 0.85) + dusk * glow * 0.55;
	vec3 L = vec3(0.0);
	float T = 1.0;
	float rag = 0.2 + 0.6 * fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));   // (each pixel's first step its own: no bands)
	// --- its rain and snow under it: curtains hanging from its base
	float shaft = 0.0;
	if (wet && falls != 0) {
		float r0 = fr0;
		float r1 = fr1;
		{
			float ds = (r1 - r0) / 7.0;
			for (int i = 0; i < 7; i++) {
				vec3 p = ro + rd * (r0 + ds * (float(i) + rag));
				vec3 u = normalize(p);
				float w = 0.0;
				for (int k = 0; k < 8; k++) {
					if ((falls & (1 << k)) == 0) continue;
					vec4 cb = cell_b[k];
					w = max(w, smoothstep(v_ck[k].z, v_ck[k].w, dot(u, cell_a[k].xyz)) * cb.x * max(cb.y, cb.z * 0.8));
				}
				if (w > 0.0) {
					float c = textureLod(noise_tex, u * scale * 6.5 + vec3(seed * 0.03 + game_time * 0.0015), 0.0).r;
					shaft += w * smoothstep(0.42, 0.7, c + w * 0.06) * ds * smoothstep(0.02, 0.12, r0 + ds * float(i));
				}
			}
			shaft = 1.0 - exp(-shaft * 9.0);
		}
	}
	// --- through the slab
	tb = min(tb, scene_d);
	if (!blocked && tb > ta && ta < 6.0) {
		float a = (game_time + amb_cloud_t) * 0.004 * speed;
		float ca = cos(a);
		float sa = sin(a);
		vec3 qs = turn(sun_dir, ca, sa);
		tb = min(tb, ta + 0.75);
		int nst = int(mix(float(steps), float(steps) * 0.65, smoothstep(0.2, 0.5, ta)));   // (those low over the horizon small and in the haze: fewer looks through them)
		float ds = (tb - ta) / float(nst);
		float t = ta + ds * rag;
		float sum = 0.0;
		float far = 0.0;
		float dark = clamp(wdark * storm_dark, 0.0, 0.66);
		float ih = 1.0 / (r_hi - r_lo);
		float fine = ta < 2.5 ? 1.0 + smoothstep(0.55, 0.4, ta) : 0.0;
		float tau_s = -1.0;                      // (the shade above it, looked up every other step in it: half its cost)
		for (int i = 0; i < nst; i++) {
			vec3 p = ro + rd * t;
			float h = (length(p) - r_lo) * ih;
			vec3 q = turn(p, ca, sa);
			float d = dens(q, h, cv, full, fine) * cyc_gap;
			if (d > 0.003) {
				if (tau_s < 0.0 || (i & 1) == 0) {
					tau_s = dens(q + qs * 0.012, h + 0.012 * ih * max(sd, 0.12), cv, full, 0.0) * 0.018;
					tau_s += dens(q + qs * 0.034, h + 0.034 * ih * max(sd, 0.12), cv, full, 0.0) * 0.03;
				}
				float tau = (d * 0.012 + tau_s) * EXT * cyc_gap;
				float lit = max(exp(-tau), 0.42 * exp(-tau * 0.3));
				lit *= mix(1.0, 1.0 - exp(-d * 5.0 - h * 1.5), mix(0.45, 1.0, smoothstep(0.0, 0.25, max(full, wdark))));    // (edges facing away from the sun a little darker: powder)
				float hh = clamp(h, 0.0, 1.0);
				vec3 c = sunc * lit * phase * (1.0 - dark * mix(1.0, 0.35, 1.0 - under)) + sky * mix(0.3, 0.8, hh) * (1.0 - dark * mix(0.55, 0.3, 1.0 - under));
				c += vec3(0.75, 0.85, 1.0) * boom * 1.6;
				float at = exp(-d * EXT * ds * opacity);
				L += T * (1.0 - at) * c;
				far += T * (1.0 - at) * t;
				sum += T * (1.0 - at);
				T *= at;
				if (T < 0.03) break;
			}
			t += ds;
		}
		if (sum > 0.0) {
			float m = far / sum * S;                     // (how far off, m: the air between takes its colour)
			float hz = (1.0 - exp(-m * 0.00022)) * mix(0.4, 1.0, under) * (1.0 - 0.4 * min(wdark, 1.0));
			L = mix(L * tint.rgb * roll, haze * sum, clamp(hz, 0.0, 0.75));
		}
	}
	float A = 1.0 - T;
	vec3 sc = mix(sky * 0.62, haze * 0.7, 0.4) * (1.0 - 0.62 * min(wdark, 1.0)) + vec3(0.7, 0.8, 1.0) * boom * 0.25;
	shaft *= 0.55;
	if (re < r_lo) {                             // (from under, the curtains stand before it)
		L = L * (1.0 - shaft) + sc * shaft;
		A = 1.0 - T * (1.0 - shaft);
	} else {
		L += T * sc * shaft;
		A = 1.0 - T * (1.0 - shaft);
	}
	ALBEDO = L;
	ALPHA = A;
}
