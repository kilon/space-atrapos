shader_type canvas_item;
// The HUD on foot as light on the inside of the automaton's visor (hud_visor.gd draws the whole HUD into `hud` first):
// bent a little towards the edges as on a curved glass, colours parting there, a soft glow, fine lines running through it,
// see-through by `clear` (Settings > Display), the world behind its plates out of focus. The glass itself: its rim's
// corners, a faint honeycomb at its edges. The middle (the sights, what's marked on the world) stays exact.
render_mode unshaded, blend_premul_alpha;

uniform sampler2D world : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D hud : filter_linear, repeat_disable;
uniform float clear : hint_range(0.0, 1.0) = 0.5;
uniform float boot = 1.0;           // 0 .. 1: the visor coming on
uniform float bend = 0.018;
uniform vec4 light : source_color = vec4(1.0, 0.52, 0.12, 1.0);

float hex(vec2 p) {   // (the distance to a honeycomb's lines)
	vec2 r = vec2(1.0, 1.7320508);
	vec2 a = mod(p, r) - r * 0.5;
	vec2 b = mod(p - r * 0.5, r) - r * 0.5;
	vec2 g = abs(dot(a, a) < dot(b, b) ? a : b);
	return 0.5 - max(dot(g, normalize(r)), g.x);
}

void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE;
	vec2 q = SCREEN_UV * 2.0 - 1.0;
	float r2 = dot(q, q);
	float edge = max(r2 - 0.25, 0.0);
	vec2 uv = 0.5 + q * 0.5 * (1.0 + bend * edge);
	// (coming on: opened from a line across the middle)
	float open = smoothstep(0.0, 1.0, boot);
	float shown = 1.0 - smoothstep(open * 1.1, open * 1.1 + 0.05, abs(q.y));
	vec2 part = q * edge * 0.0006;
	vec4 c = texture(hud, uv);
	vec2 ra = texture(hud, uv + part).ra;
	vec2 ba = texture(hud, uv - part).ba;
	c = vec4(ra.x, c.g, ba.x, max(c.a, max(ra.y, ba.y)));
	// The glow: the light round every lit line.
	vec3 g = vec3(0.0);
	for (int i = 0; i < 6; i++) {
		vec2 d = vec2(cos(float(i) * 1.0472), sin(float(i) * 1.0472));
		g += texture(hud, uv + d * px * 3.0).rgb * 0.62 + texture(hud, uv + d.yx * px * 8.0).rgb * 0.38;
	}
	g = g / 6.0;
	float line = 0.5 + 0.5 * cos(FRAGCOORD.y * 2.0943951);       // (every third row)
	float band = exp(-pow((fract(TIME * 0.11) * 3.0 - 1.0 - q.y) * 5.0, 2.0));
	float beam = (1.0 - 0.16 * line) * (1.0 + 0.16 * band) * (0.985 + 0.015 * sin(TIME * 37.0));
	float k = (1.0 - clear) * shown;
	// (light more than paint: what's lit shines on top of what it covers)
	float lum = clamp(max(c.r, max(c.g, c.b)) * 1.6, 0.0, 1.0);
	vec3 rgb = (c.rgb * beam * mix(1.0, 1.5, lum * clear) + g * 0.28) * k;
	float a = c.a * k;
	// The glass: the rim's corners, a honeycomb fading in towards the edges.
	float asp = px.y / px.x;
	float f = pow(abs(q.x), 5.0) + pow(abs(q.y), 5.0);
	float w = fwidth(f);
	float rim = 1.0 - smoothstep(0.0, 1.6, abs(f - 1.42) / max(w, 1e-5));
	float halo = exp(-abs(f - 1.42) * 9.0);
	float out_ = smoothstep(1.38, 1.62, f);
	float cell = 1.0 - smoothstep(0.02, 0.06, hex(q * vec2(asp, 1.0) * 17.0));
	float under = 1.0 - c.a;
	float gl = (rim * 0.75 + halo * 0.1 + cell * smoothstep(0.75, 1.9, r2) * 0.055 * (1.0 + band)) * under;
	rgb += light.rgb * gl * (0.35 + 0.65 * k) * shown;
	a = max(a, out_ * 0.55 * shown);
	// (the line it opens from)
	float seam = exp(-abs(abs(q.y) - open * 1.1) * 60.0) * (1.0 - open);
	rgb += light.rgb * seam * 0.6;
	// (behind the plates the world's a little out of focus: the letters on them stay readable, as see-through as they are)
	float frost = smoothstep(0.25, 0.7, c.a) * shown;
	vec3 far = textureLod(world, SCREEN_UV, 3.2).rgb;
	COLOR = vec4(rgb + far * (1.0 - a) * frost, mix(a, 1.0, frost));
}
