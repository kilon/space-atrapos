shader_type canvas_item;
// A model view shown as a hologram (the Character page): its light and shade in the one amber, fine scan lines, a brighter
// edge, a band of light climbing it.
uniform vec4 tint : source_color = vec4(1.0, 0.55, 0.16, 1.0);
uniform vec4 lit : source_color = vec4(1.0, 0.86, 0.55, 1.0);

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float a = c.a;
	vec2 px = TEXTURE_PIXEL_SIZE * 1.6;
	float around = min(min(texture(TEXTURE, UV + vec2(px.x, 0.0)).a, texture(TEXTURE, UV - vec2(px.x, 0.0)).a),
		min(texture(TEXTURE, UV + vec2(0.0, px.y)).a, texture(TEXTURE, UV - vec2(0.0, px.y)).a));
	float edge = a * (1.0 - around);
	float l = dot(c.rgb, vec3(0.3, 0.59, 0.11));
	float scan = 0.78 + 0.22 * step(0.5, fract(UV.y / TEXTURE_PIXEL_SIZE.y / 4.0));
	float d = fract(UV.y + TIME * 0.12);
	float band = smoothstep(0.93, 1.0, d) * 0.5;
	vec3 col = mix(mix(tint.rgb * 0.12, tint.rgb * 0.85, smoothstep(0.03, 0.6, l)), lit.rgb, smoothstep(0.62, 1.0, l) * 0.7) + tint.rgb * band;
	COLOR = vec4(col * scan + lit.rgb * edge * 0.8, a * mix(0.6, 0.92, max(edge, l)));
}
