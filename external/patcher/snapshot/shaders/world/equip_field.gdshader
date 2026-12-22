shader_type spatial;
// An energy shield's field (EquipmentLook's buckler_field / aegis_field: a shallow lens of light out from the
// emitter on the off forearm - EquipRig): a faint shimmer while it holds a charge - a hexagon lattice, a bright
// rim, light running across it - flaring where a hit lands on it (`flash`), gone when it gives out (`charge` 0),
// back as it recharges. UV: the lens's own coordinates (-1..1 across it). Instance uniforms set by EquipNode.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#ifndef GAME_TIME_DECL
#define GAME_TIME_DECL
global uniform float game_time;   // (the world's clock: stops while the game is paused - TIME never does; scripts/core/game_clock.gd)
#endif

instance uniform float charge = 1.0;     // 0 given out .. 1 full
instance uniform float flash = 0.0;      // 1 at a hit .. 0
uniform vec3 tint : source_color = vec3(0.35, 0.78, 1.0);
uniform vec3 spent_tint : source_color = vec3(1.0, 0.4, 0.25);

// The distance to the nearest hexagon edge (0 on an edge) on a hex lattice.
float hex_edge(vec2 p) {
	const vec2 s = vec2(1.0, 1.7320508);
	vec4 c = floor(vec4(p, p - vec2(0.5, 1.0)) / s.xyxy) + 0.5;
	vec4 h = vec4(p - c.xy * s, p - (c.zw + 0.5) * s);
	vec2 q = dot(h.xy, h.xy) < dot(h.zw, h.zw) ? h.xy : h.zw;
	q = abs(q);
	return 0.5 - max(dot(q, s * 0.5), q.x);
}

void fragment() {
	vec2 uv = UV;
	float r = length(uv);
	float rim = smoothstep(0.78, 0.98, r) * (1.0 - smoothstep(0.98, 1.02, r));
	float edge = 1.0 - smoothstep(0.0, 0.06, hex_edge(uv * 5.5));
	float run = 0.5 + 0.5 * sin(uv.x * 7.0 + uv.y * 4.0 - game_time * 3.1);    // (light running across it)
	float ripple = 0.5 + 0.5 * sin(r * 22.0 - game_time * 5.0);
	float c = clamp(charge, 0.0, 1.0);
	float f = clamp(flash, 0.0, 1.0);
	float fres = pow(clamp(1.0 - abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.0);
	float k = c * (0.05 + edge * 0.1 * (0.5 + run) + rim * 0.55 + fres * 0.12 + ripple * 0.03)
		+ f * (0.35 + edge * 0.9 + rim * 0.6) * (1.0 - smoothstep(0.0, 1.05, r * (1.2 - f * 0.5)));
	vec3 col = mix(spent_tint, tint, smoothstep(0.0, 0.25, c));
	ALBEDO = col * k * 1.8;
	ALPHA = clamp(k, 0.0, 1.0);
}
