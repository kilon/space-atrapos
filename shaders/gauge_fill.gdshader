shader_type canvas_item;
// HealthGauge: a silhouette (the texture's opaque part) as a hologram - its edge a bright line, inside it fine scan lines
// lit up to `level` (0..1 of its height), the lit edge bright, a slow sweep passing up it; above it dark glass.
// (2026-12-22: a cockpit's instrument - before, red liquid with bubbles.)
uniform float level = 1.0;
uniform vec4 liquid : source_color = vec4(1.0, 0.24, 0.14, 1.0);
uniform vec4 glass : source_color = vec4(0.05, 0.03, 0.02, 0.6);
uniform vec4 rim : source_color = vec4(1.0, 0.66, 0.5, 1.0);
uniform vec2 px = vec2(0.012, 0.012);   // the outline's width, in UV
uniform float seed = 0.0;

void fragment() {
	float a = texture(TEXTURE, UV).a;
	vec2 q = px * 0.62;
	float n = min(min(texture(TEXTURE, UV + vec2(q.x, 0.0)).a, texture(TEXTURE, UV - vec2(q.x, 0.0)).a),
		min(texture(TEXTURE, UV + vec2(0.0, q.y)).a, texture(TEXTURE, UV - vec2(0.0, q.y)).a));
	float inside = smoothstep(0.25, 0.5, a);
	float edge = inside * (1.0 - smoothstep(0.25, 0.5, n));
	float surf = 1.0 - level;
	float wet = step(surf, UV.y) * step(0.001, level);
	float scan = 0.72 + 0.28 * smoothstep(-0.2, 0.5, sin(UV.y * 150.0));
	float deep = clamp((UV.y - surf) * 1.1, 0.0, 1.0);
	float t = fract((TIME + seed) * 0.22) * 1.5 - 0.2;
	float sweep = exp(-pow((1.0 - UV.y - t) * 16.0, 2.0));
	vec3 col = mix(liquid.rgb * 1.15, liquid.rgb * 0.55, deep) * scan + sweep * vec3(0.5, 0.3, 0.2);
	col += (1.0 - smoothstep(0.0, 0.02, abs(UV.y - surf))) * step(level, 0.999) * 0.6;
	vec4 o = mix(glass, vec4(col, 0.88), wet);
	o = mix(o, vec4(rim.rgb, 1.0), edge * (0.55 + 0.45 * wet));
	o.a *= inside;
	COLOR = o;
}
