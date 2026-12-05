shader_type spatial;
// A ship's wake (SeaShip): the churned white water behind its stern and spreading out from its
// bow - one strip mesh, UV.x across it (0 .. 1, the middle 0.5), UV.y along it (0 at the hull,
// 1 its far end). Foam in streaks that stream back from the ship as it goes (`speed_k`: 0 at
// rest - none - 1 at its cruising speed), broken by noise, thinning out to nothing at its end
// and its edges; lying on the waves (the sea's own clock moves them: a little lift over its surface).
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

instance uniform float speed_k = 0.0;
instance uniform float run = 0.0;      // (m it's come: the foam streams back with it)

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	float across = abs(UV.x - 0.5) * 2.0;
	float along = UV.y;
	vec2 q = vec2(UV.x * 9.0, along * 26.0 + run * 0.35);
	float n = vnoise(q) * 0.6 + vnoise(q * 2.7 + vec2(3.1, 1.7)) * 0.4;
	float streak = smoothstep(0.35, 0.75, n);
	float body = (1.0 - smoothstep(0.55, 1.0, across)) * (1.0 - smoothstep(0.2, 1.0, along));
	float a = clamp(streak * body * speed_k * 1.2, 0.0, 0.85);
	ALBEDO = vec3(0.93, 0.96, 0.98);
	ROUGHNESS = 0.55;
	SPECULAR = 0.3;
	ALPHA = a;
}
