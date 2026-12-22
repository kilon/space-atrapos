// The rainbow (WeatherAir: a ball round your eye): 42 degrees from the point opposite the sun, red outside, the sky a
// little brighter within it; the fainter second one, turned about, at 51. Behind what stands nearer than its ball.
shader_type spatial;
render_mode unshaded, cull_front, blend_add, depth_draw_never, fog_disabled, shadows_disabled;

uniform float k = 0.0;
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform vec3 up = vec3(0.0, 1.0, 0.0);

varying vec3 dir;

void vertex() { dir = VERTEX; }

vec3 band(float a, vec3 at, float w) {
	vec3 x = (vec3(a) - at) / w;
	return exp(-x * x);
}

void fragment() {
	vec3 d = normalize(dir);
	float a = degrees(acos(clamp(-dot(d, sun_dir), -1.0, 1.0)));
	vec3 c = band(a, vec3(42.2, 41.25, 40.3), 0.62) * vec3(1.0, 0.82, 1.0);
	c += vec3(0.35, 0.0, 0.5) * exp(-pow((a - 39.6) / 0.5, 2.0));                    // (violet)
	c += band(a, vec3(50.5, 51.6, 52.8), 0.95) * 0.22;
	c += vec3(0.10) * smoothstep(41.0, 38.0, a) * smoothstep(12.0, 36.0, a);
	float e = dot(d, up);
	ALBEDO = c * k * smoothstep(-0.03, 0.05, e) * (1.0 - 0.35 * smoothstep(0.1, 0.6, e));
}
