// A catch's skin (FishLook): the vertex colours under what each part is made of - UV2.y, FishLook's makers:
// 0 a bony fish's flank (rows of scales, the gill cover, the lateral line, a silver sheen), 1 a fin's membrane on its
// rays, 2 an eye (an iris round a pupil under a wet lens), 3 plain (teeth, barbels), 4 bare skin (sharks' fine
// shagreen, eels' slime, octopuses' pimples). Flank and skin: UV = (0 snout .. 1 tail, the ring's sine), UV2.x its
// cosine. A fin: UV = its point from where its rays spread, UV2.x = rays per radian. An eye: UV.x = how far round
// from its front. Detail fades with distance.
shader_type spatial;

varying vec3 v_pos;

float hash(vec2 p) {
	uvec2 q = uvec2(ivec2(floor(p + 0.5)) + ivec2(32768)) * uvec2(1597334673u, 3812015801u);
	uint n = (q.x ^ q.y) * 1597334673u;
	n ^= n >> 15u;
	n *= 2246822519u;
	n ^= n >> 13u;
	return float(n >> 8u) * (1.0 / 16777216.0);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

// a surface's normal leaned by the height `h` drawn on it (screen-space slopes)
vec3 bump(vec3 n, vec3 p, float h, float k) {
	vec3 dx = dFdx(p);
	vec3 dy = dFdy(p);
	vec3 r1 = cross(dy, n);
	vec3 r2 = cross(n, dx);
	float det = dot(dx, r1);
	vec3 g = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
	return normalize(max(abs(det), 1e-12) * n - g * k);
}

void vertex() {
	v_pos = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 c = pow(clamp(COLOR.rgb, vec3(0.0), vec3(1.0)), vec3(2.2));   // (0 .. 1: far off the anti-aliasing reads the colour past a face's edge - pow() of less than 0 is no number, over 1 a flash: balls of light in the glow)
	float part = floor(UV2.y + 0.5);
	float rough = 0.36;
	float spec = 0.6;
	float metal = 0.08;
	float coat = 0.5;
	float h = 0.0;                       // (relief, m)
	float unit = max(length(dFdx(v_pos)), 1e-6) / max(length(dFdx(UV)), 1e-6);   // (m a UV unit, about)
	if (part < 0.5) {
		float ang = atan(UV.y, UV2.x);
		vec2 g = vec2(UV.x * 62.0, ang * 7.0);
		float fade = 1.0 - smoothstep(0.25, 0.8, fwidth(UV.x * 62.0));
		float body = smoothstep(0.215, 0.25, UV.x + UV.y * UV.y * 0.03);
		// each scale a fan laid over the next: rows shifted by half
		float best = 0.0;
		float tone = 0.5;
		for (int k = 0; k < 2; k++) {
			vec2 q = g + vec2(float(k) * 0.5 * 2.0 * 0.5, float(k) * 0.5);
			vec2 id = floor(q);
			vec2 f = fract(q) - vec2(0.35, 0.5);
			float d = length(f * vec2(0.95, 1.15));
			float up = 1.0 - smoothstep(0.30, 0.56, d);
			if (up > best) {
				best = up;
				tone = hash(id + float(k) * 17.0);
			}
		}
		float lum = dot(c, vec3(0.3, 0.6, 0.1));
		c *= mix(1.0, mix(0.62, 1.1, best) * mix(0.9, 1.12, tone), body * fade);
		h += best * 0.0022 * body * fade;
		// silver where the flank is pale
		float silver = smoothstep(0.12, 0.6, lum) * (1.0 - smoothstep(0.5, 0.95, UV.y));
		metal = mix(metal, 0.3, silver * body);
		rough = mix(rough, 0.3, silver);
		// the lateral line
		float ll = abs(ang - 0.42 + 0.35 * smoothstep(0.2, 0.7, UV.x)) * step(0.0, UV2.x) + abs(PI - ang - 0.42 + 0.35 * smoothstep(0.2, 0.7, UV.x)) * step(UV2.x, 0.0);
		c *= 1.0 - 0.35 * (1.0 - smoothstep(0.02, 0.06, ll)) * body * step(0.5, fract(UV.x * 62.0) + 0.2);
		// the gill cover: its edge a dark crease round, the plate before it
		float side = 1.0 - smoothstep(0.75, 0.95, abs(UV.y));
		float ge = UV.x - (0.232 - 0.075 * UV.y * UV.y);
		h -= 0.012 * exp(-pow(ge / 0.006, 2.0)) * side;
		c *= 1.0 - 0.6 * exp(-pow(ge / 0.0045, 2.0)) * side;
		float pe = UV.x - (0.165 - 0.05 * UV.y * UV.y);
		h -= 0.005 * exp(-pow(pe / 0.005, 2.0)) * side;
		c *= 1.0 - 0.25 * exp(-pow(pe / 0.005, 2.0)) * side;
		// the mouth: a line back from the snout, down a little
		float me = UV.y + 0.28 + UV.x * 5.0;
		float ml = exp(-pow(me / 0.09, 2.0)) * (1.0 - smoothstep(0.05, 0.075, UV.x)) * smoothstep(0.0, 0.01, UV.x);
		c = mix(c, vec3(0.05, 0.02, 0.02), ml * 0.85);
		h -= ml * 0.008;
	} else if (part < 1.5) {
		// the membrane between its rays: thinner, paler, the light through it
		float a = atan(UV.y, UV.x) * UV2.x;
		float fr = 1.0 - smoothstep(0.35, 0.9, fwidth(a));
		float ray = 1.0 - smoothstep(0.10, 0.32, abs(fract(a) - 0.5));
		float seg = smoothstep(0.35, 0.5, abs(fract(length(UV) * 90.0) - 0.5));
		c *= mix(1.0, mix(1.22, 0.55, ray) * mix(1.0, 0.86, ray * seg), fr);
		h += ray * 0.0025 * fr;
		BACKLIGHT = c * mix(0.55, 0.15, ray);
		rough = 0.42;
		metal = 0.0;
	} else if (part < 2.5) {
		float r = acos(clamp(UV.x, -1.0, 1.0));
		float fil = 0.75 + 0.5 * noise(vec2(UV.y * 40.0, r * 3.0));
		vec3 iris = c * fil * mix(1.25, 0.55, smoothstep(0.55, 1.15, r));
		c = mix(vec3(0.006), iris, smoothstep(0.56, 0.62, r));
		c = mix(c, c * 0.15, smoothstep(1.1, 1.3, r));
		rough = 0.06;
		metal = 0.0;
		coat = 1.0;
	} else if (part > 3.5) {
		vec2 g = vec2(UV.x * 260.0, atan(UV.y, UV2.x) * 34.0);
		float fade = 1.0 - smoothstep(0.3, 1.0, fwidth(UV.x * 260.0));
		float n = noise(g);
		float n2 = noise(vec2(UV.x * 40.0, atan(UV.y, UV2.x) * 5.0));
		c *= mix(1.0, mix(0.84, 1.14, n), fade) * mix(0.9, 1.1, n2);
		h += n * 0.0012 * fade;
	}
	ALBEDO = c;
	NORMAL = bump(NORMAL, v_pos, h * unit * (part < 1.5 ? 1.0 : 0.6), 1.0);
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = spec;
	CLEARCOAT = coat;
	CLEARCOAT_ROUGHNESS = 0.18;
}
