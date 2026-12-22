shader_type spatial;
render_mode cull_back, depth_draw_opaque;
// A beast's one skin, painted from its reference sheet (tools/make_trex.py): the sheet's views laid on in its rest pose -
// from the side, from above, from the front -, each where the skin faces it, melted together between; the relief from the
// same, and a fine grain of scales close to. CUSTOM0: the vertex's rest place; COLOR: a claw, a tooth, the mouth's
// inside; CUSTOM1: its rest normal, how much it is a limb's (a limb's own picture over the body's).
// Laid out in the rest pose, so the scales bend with the skin and never swim over it.

#include "res://shaders/world/relief.gdshaderinc"

uniform sampler2D skin_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D relief_tex : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 tint : source_color = vec4(1.0);

const float K = 12.2 / 1484.0;
const float KT = 12.2 / 689.0;
const float KF = 0.0081;
const vec2 SIZE = vec2(3072.0, 2560.0);

varying vec3 v_p;
varying vec3 v_n;
varying float v_limb;

void vertex() {
	v_p = CUSTOM0.xyz;
	v_n = CUSTOM1.xyz;
	v_limb = CUSTOM1.w;
}

// Scales: cells `x` round, their middles raised; xy the slope, z the height.
vec3 scales(vec2 x) {
	vec2 i = floor(x);
	vec2 f = x - i;
	float d1 = 9.0, d2 = 9.0;
	vec2 g = vec2(0.0);
	for (int a = -1; a <= 1; a++) {
		for (int b = -1; b <= 1; b++) {
			vec2 o = vec2(float(a), float(b));
			vec2 r = o + 0.5 + 0.38 * (vec2(rl_hash2(i + o), rl_hash2(i + o + 57.0)) * 2.0 - 1.0) - f;
			float d = dot(r, r);
			if (d < d1) { d2 = d1; d1 = d; g = r; } else if (d < d2) { d2 = d; }
		}
	}
	float e = smoothstep(0.0, 0.25, sqrt(d2) - sqrt(d1));
	return vec3(-g * (1.0 - e), e);
}

void fragment() {
	vec3 n = normalize(v_n);
	vec3 p = v_p;
	float s = p.z + 5.3;
	float skin = 1.0 - smoothstep(0.2, 0.6, max(COLOR.r, max(COLOR.g, COLOR.b)));
	// --- how much each view shows it
	float head = 1.0 - smoothstep(1.3, 1.9, s);
	float wt = pow(max(n.y, 0.0), 2.5) * smoothstep(-0.2, 0.3, p.y - 1.2);
	float wf = pow(max(-n.z, 0.0), 3.0) * mix(0.75, 1.0, head) * (1.0 - smoothstep(2.9, 3.5, s) * step(2.4, p.y));
	float wb = pow(max(-n.y, 0.0), 3.0) * 1.2;
	float ws = pow(abs(n.x), 2.0) + 0.04;
	float low = pow(max(n.y, 0.0), 2.0) * (1.0 - smoothstep(1.0, 1.5, p.y));   // (the feet's tops: the front view's)
	wf += low * 0.6;
	ws += low * 0.2;
	float sum = ws + wt + wf + wb;
	ws /= sum; wt /= sum; wf /= sum; wb /= sum;
	vec2 sp = vec2(s / K + 18.0, 698.5 - p.y / K);
	vec2 us = vec2((sp.x - 10.0) * 2.0, (sp.y - 90.0) * 2.0) / SIZE;
	vec2 ub = vec2(sp.x - 10.0, sp.y - 90.0 + 1700.0) / SIZE;
	vec2 ut = vec2((s / KT + 9.0) * 2.0, (p.x / KT + 100.5) * 2.0 + 1250.0) / SIZE;
	vec2 uf = vec2((p.x / KF + 180.5) * 2.0 + 1560.0, (sp.y - 90.0) * 2.0 + 1250.0) / SIZE;
	float near_limb = smoothstep(2.6, 2.8, s) * (1.0 - smoothstep(6.4, 6.6, s));   // (where the body has its own picture)
	float own = near_limb * (1.0 - smoothstep(0.15, 0.6, v_limb));
	vec3 cs = mix(texture(skin_tex, us).rgb, texture(skin_tex, ub).rgb, own);
	vec3 rs = mix(texture(relief_tex, us).rgb, texture(relief_tex, ub).rgb, own);
	vec3 ct = texture(skin_tex, ut).rgb;
	vec3 rt = texture(relief_tex, ut).rgb;
	vec3 cf = texture(skin_tex, uf).rgb;
	vec3 rf = texture(relief_tex, uf).rgb;
	float grain = rl_noise3(p * 3.1).x * 0.6 + rl_noise3(p * 9.0).x * 0.4;
	vec3 cb = mix(vec3(0.17, 0.11, 0.055), vec3(0.29, 0.20, 0.11), grain) * mix(0.75, 1.0, smoothstep(0.5, 2.0, p.y));
	vec3 c = cs * ws * mix(1.0, 0.8, smoothstep(0.1, 0.7, n.y)) + ct * wt * 0.72 + cf * wf + cb * wb;
	// --- the relief, as a gradient in the rest pose
	vec3 g = vec3(0.0, -(rs.y - 0.5), rs.x - 0.5) * ws + vec3(rt.y - 0.5, 0.0, rt.x - 0.5) * wt + vec3(rf.x - 0.5, -(rf.y - 0.5), 0.0) * wf;
	float cav = rs.z * ws + rt.z * wt + rf.z * wf + 0.5 * wb;
	float dist = length(VERTEX);
	float close = 1.0 - smoothstep(5.0, 16.0, dist);
	if (close > 0.0 && skin > 0.0) {
		vec2 q = abs(n.x) > max(abs(n.y), abs(n.z)) ? p.zy : (abs(n.y) > abs(n.z) ? p.zx : p.xy);
		float size = mix(26.0, 46.0, head);
		vec3 sc = scales(q * size);
		vec3 gs = abs(n.x) > max(abs(n.y), abs(n.z)) ? vec3(0.0, sc.y, sc.x) : (abs(n.y) > abs(n.z) ? vec3(sc.y, 0.0, sc.x) : vec3(sc.x, sc.y, 0.0));
		g += gs * 0.25 * close;
		c *= mix(1.0, 0.86 + 0.16 * sc.z, close * 0.8);
	}
	float rough = mix(0.86, 0.62, cav);
	float spec = 0.35;
	float ao = mix(0.45, 1.0, smoothstep(0.1, 0.6, cav));
	float bump = 1.0;
	c *= mix(0.74, 1.02, smoothstep(0.15, 0.7, cav)) * vec3(0.68, 0.615, 0.60);   // (the creases dark; the sheet's picture is lit already)
	c = max(mix(vec3(dot(c, vec3(0.3, 0.55, 0.15))), c, 1.04), vec3(0.0));
	g *= skin;
	float claw = smoothstep(0.35, 0.65, COLOR.r), tooth = smoothstep(0.35, 0.65, COLOR.g), mouth = smoothstep(0.35, 0.65, COLOR.b);
	vec3 horn = mix(vec3(0.012, 0.012, 0.014), vec3(0.05, 0.047, 0.045), rl_noise3(p * 30.0).x);
	vec3 ivory = mix(vec3(0.27, 0.17, 0.07), vec3(0.44, 0.34, 0.19), rl_noise3(p * 40.0).x);
	vec3 gum = mix(vec3(0.02, 0.003, 0.003), vec3(0.085, 0.018, 0.016), rl_noise3(p * vec3(26.0, 26.0, 12.0)).x) * mix(0.35, 1.0, smoothstep(1.5, 0.3, s));
	c = mix(mix(mix(c, horn, claw), gum, mouth), ivory, tooth);
	rough = mix(rough, 0.3, max(claw, max(tooth, mouth)));
	spec = mix(spec, 0.5, max(claw, max(tooth, mouth)));
	ao = mix(ao, 1.0, max(claw, tooth));
	ao = mix(ao, 0.6, mouth);
	vec3 eye_at = vec3(abs(p.x) - 0.33, p.y - 4.386, p.z + 4.195);
	float eye_r = length(cross(eye_at, vec3(0.83, 0.0, -0.558))) + (length(eye_at) > 0.12 ? 1.0 : 0.0);   // (it looks out and ahead)
	float eye = 1.0 - smoothstep(0.040, 0.050, eye_r);   // (its eye: wet)
	if (eye > 0.0 && skin > 0.5) {
		float r = eye_r / 0.045;
		vec3 iris = mix(vec3(0.52, 0.23, 0.02), vec3(0.14, 0.045, 0.004), smoothstep(0.45, 0.95, r));
		iris = mix(vec3(0.004), iris, smoothstep(0.30, 0.38, r));
		c = mix(c, iris, eye);
		rough = mix(rough, 0.06, eye); spec = mix(spec, 0.6, eye); g *= 1.0 - eye;
		ao = 1.0;
	}
	ALBEDO = c * tint.rgb;
	ROUGHNESS = rough;
	SPECULAR = spec;
	AO = ao;
	AO_LIGHT_AFFECT = 0.45;
	// (the mesh's tangent: the rest pose's Z along the skin)
	vec3 t = normalize(vec3(0.0, 0.0, 1.0) - n * n.z + vec3(0.0, 1e-4, 0.0));
	vec3 b = cross(n, t);
	NORMAL_MAP = normalize(vec3(-dot(g, t) * bump * 2.0, -dot(g, b) * bump * 2.0, 1.0)) * 0.5 + 0.5;
}
