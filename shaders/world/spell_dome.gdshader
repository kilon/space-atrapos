// The Aegis Dome (spell_look.gd): a shell of light round you - bright at its rim (fresnel), a faint hexagon
// lattice over it slowly turning, a ripple of light where it's struck. Per instance: `fade` (raised, falling),
// `hit` (a blow soaked just now).
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, blend_add, fog_disabled;
#ifndef GAME_TIME_DECL
#define GAME_TIME_DECL
global uniform float game_time;   // (the world's clock: stops while the game is paused - TIME never does; scripts/core/game_clock.gd)
#endif

uniform vec4 tint : source_color = vec4(0.5, 0.78, 1.0, 1.0);
uniform float intensity = 1.0;
instance uniform float fade = 1.0;
instance uniform float hit = 0.0;

varying vec3 local_pos;

void vertex() {
	local_pos = VERTEX;
}

float hex_edge(vec2 p) {
	p *= 6.0;
	vec2 r = vec2(1.0, 1.7320508);
	vec2 h = r * 0.5;
	vec2 a = mod(p, r) - h;
	vec2 b = mod(p - h, r) - h;
	vec2 g = dot(a, a) < dot(b, b) ? a : b;
	vec2 q = abs(g);
	float d = max(dot(q, normalize(r)), q.x);
	return smoothstep(0.42, 0.5, d);
}

void fragment() {
	float f = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	float rim = pow(f, 3.5);
	vec3 n = normalize(local_pos);
	vec2 uv = vec2(atan(n.z, n.x) + game_time * 0.15, n.y * 1.6);
	float lattice = hex_edge(uv);
	float ground = smoothstep(0.0, 0.25, n.y + 0.05);
	float pulse = 0.85 + 0.15 * sin(game_time * 3.0 + n.y * 9.0);
	float glow = rim * 0.9 + lattice * (0.05 + rim * 0.3) + 0.012 + hit * (0.08 + rim * 0.5);
	ALBEDO = tint.rgb * glow * intensity * fade * pulse * ground;
}
