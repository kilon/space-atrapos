shader_type canvas_item;
// HealthGauge: a ring (inner..outer, of the rect's half-size) as a row of lit segments, filled from its foot up both
// sides as high as `level` (0..1 of its height) - the last lit one bright, a slow pulse of light running up it; the empty
// ones dark glass; a hairline on its outer edge, short marks at the quarters. (2026-12-22: a cockpit's instrument - before,
// thick rings of liquid.)
uniform float level = 1.0;
uniform float inner = 0.78;
uniform float outer = 0.97;
uniform vec4 liquid : source_color = vec4(0.2, 0.55, 1.0, 1.0);
uniform vec4 glass : source_color = vec4(0.04, 0.06, 0.12, 0.7);
uniform vec4 rim : source_color = vec4(0.55, 0.85, 1.0, 1.0);
uniform float seed = 3.0;
uniform float segments = 30.0;   // (a side)

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float d = length(p);
	float aa = fwidth(d);
	float w = outer - inner;
	// (the lit band: the middle of the ring's width - air each side of it)
	float r0 = inner + w * 0.28;
	float r1 = inner + w * 0.74;
	float band = smoothstep(r0 - aa, r0 + aa, d) * (1.0 - smoothstep(r1 - aa, r1 + aa, d));
	float back = smoothstep(inner - aa, inner + aa, d) * (1.0 - smoothstep(outer - aa, outer + aa, d));
	float a = acos(clamp(p.y / max(d, 1e-4), -1.0, 1.0)) / PI;   // (0 at the foot, 1 at the top, either side)
	float s = a * segments;
	float k = (floor(s) + 0.5) / segments;
	float px = aa / max(d, 0.1) / PI * segments;                 // (a pixel, in segments)
	float gap = smoothstep(0.10 - px, 0.10 + px, fract(s)) * (1.0 - smoothstep(0.90 - px, 0.90 + px, fract(s)));
	float h = (1.0 - cos(k * PI)) * 0.5;                         // (its height in the ring)
	float on = step(h, level) * step(0.001, level);
	float tip = on * (1.0 - smoothstep(0.0, 0.05, level - h)) * step(level, 0.999);
	float run = exp(-pow((a - fract((TIME + seed) * 0.16) * 1.4) * 9.0, 2.0));
	vec3 lit = liquid.rgb * (0.82 + 0.35 * k + 0.45 * run) + tip * 0.5;
	vec4 o = vec4(0.03, 0.018, 0.008, 0.42 * back);
	vec4 seg = mix(vec4(liquid.rgb, 0.14), vec4(lit, 0.96), on);
	o = mix(o, seg, band * gap * max(seg.a, 0.14));
	o.a = max(o.a, band * gap * seg.a);
	// (its glow on the glass)
	o.rgb += liquid.rgb * on * back * (1.0 - band) * 0.16;
	float line = 1.0 - smoothstep(aa * 0.5, aa * 1.6, abs(d - outer + aa));
	float q = min(abs(p.x), abs(p.y));
	float mark = (1.0 - smoothstep(0.012, 0.012 + aa, q)) * smoothstep(r1 + aa, r1 + aa * 2.0, d) * (1.0 - smoothstep(outer - aa, outer, d));
	float e = clamp(line * 0.6 + mark, 0.0, 1.0);
	o = mix(o, vec4(rim.rgb, 0.9), e * 0.8);
	COLOR = o;
}
