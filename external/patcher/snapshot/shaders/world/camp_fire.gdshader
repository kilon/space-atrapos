shader_type spatial;
// A camp fire's particles (pirate_camp_look.gd fire_fx): mode 0 a tongue of flame, 1 a spark, 2 smoke - drawn soft on a
// quad turned to the camera (a flame only about the upright), no textures.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_mix;

uniform int mode = 0;
varying float seed;

float h2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float n2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1.0, 0.0)), f.x), mix(h2(i + vec2(0.0, 1.0)), h2(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	seed = h2(vec2(float(INSTANCE_ID), 3.7));
	vec3 up = mode == 0 ? normalize(MODEL_MATRIX[1].xyz) : INV_VIEW_MATRIX[1].xyz;
	vec3 at = MODEL_MATRIX[3].xyz;
	vec3 fw = normalize(INV_VIEW_MATRIX[3].xyz - at);
	vec3 rt = normalize(cross(up, fw));
	float sc = length(MODEL_MATRIX[1].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(rt * sc, 0.0), vec4(up * sc, 0.0), vec4(fw * sc, 0.0), vec4(at, 1.0));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	p.y = -p.y;
	float a;
	vec3 col = COLOR.rgb;
	if (mode == 0) {
		float y = p.y * 0.5 + 0.5;
		float w = n2(vec2(p.x * 2.5 + seed * 31.0, y * 2.2 - TIME * 2.6 + seed * 17.0)) - 0.5;
		float x = p.x + w * 0.9 * y;
		float wd = 0.62 * sqrt(max(y, 0.0) * 4.0) * pow(max(1.0 - y, 0.0), 0.9);
		a = smoothstep(wd, wd * 0.25, abs(x)) * smoothstep(0.0, 0.12, y) * step(0.001, wd);
		col = mix(col, vec3(1.0, 0.82, 0.42), a * a * (1.0 - y) * 0.9) * 2.6;
	} else if (mode == 1) {
		a = smoothstep(1.0, 0.2, length(p));
		col *= 5.0;
	} else {
		float n = n2(p * 2.4 + seed * 40.0) * 0.6 + n2(p * 5.1 - seed * 23.0) * 0.4;
		a = smoothstep(1.0, 0.1, length(p) + (n - 0.5) * 0.7);
	}
	ALBEDO = col;
	ALPHA = clamp(a * COLOR.a, 0.0, 1.0);
}
