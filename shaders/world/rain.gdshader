// A falling drop (WeatherLook "rain": its particle's strip, Y along its fall): the thin smear a camera catches of it, turned
// to the eye - soft across and at its ends, never thinner than a pixel (fainter instead: no hard, crawling lines). Clear
// water: it has no colour of its own, only the sky's light (`sky`, WeatherFx) and what the sun, the lamps and the lightning
// send through it - most when they're behind it.
shader_type spatial;
render_mode cull_disabled, depth_draw_never, blend_mix, shadows_disabled, specular_disabled, ambient_light_disabled, fog_disabled;

uniform vec4 tint : source_color = vec4(0.9, 0.95, 1.0, 1.0);
uniform vec3 sky = vec3(0.3, 0.32, 0.36);
uniform float opacity = 1.0;
uniform float bright = 1.0;
uniform float glow = 0.0;
uniform float near = 1.0;            // (x: how near your eye it goes out of focus, and away)
uniform float width = 0.0016;        // half a drop's (m)
uniform float gain = 4.5;            // (what a pixel only partly covered still shows)
uniform float lamp = 0.8;

varying vec2 v_p;
varying float v_a;

float hash(float n) { return fract(sin(n * 12.9898) * 43758.5453); }

void vertex() {
	vec3 c = MODEL_MATRIX[3].xyz;
	float size = length(MODEL_MATRIX[1].xyz);
	vec3 ax = MODEL_MATRIX[1].xyz / max(size, 1e-5);
	float h = hash(float(INSTANCE_ID) + 0.37);
	float h2 = hash(float(INSTANCE_ID) * 1.7 + 4.1);
	vec3 p = c + ax * VERTEX.y * size * mix(0.3, 0.65, h);
	vec3 to = p - CAMERA_POSITION_WORLD;
	float d = max(length(to), 0.05);
	vec3 side = normalize(cross(ax, to) + vec3(1e-5));
	float px = 2.0 * d / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y);
	float w0 = width * size * mix(0.7, 1.4, h2) * (abs(VERTEX.x) / 0.0045);
	float blur = 0.0025 * near * (1.0 - smoothstep(0.6, 2.5, d / max(near, 0.01)));   // (by your eye: out of focus)
	float w = max(w0, px * 0.8) + blur;
	v_a = min(w0 / w * gain, 1.0) * mix(0.45, 0.9, h2) * smoothstep(1.0 * near, 4.0 * near, d);
	v_p = vec2(sign(VERTEX.x), sign(VERTEX.y));
	p += side * sign(VERTEX.x) * w * 1.5;
	VERTEX = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
	NORMAL = normalize(-VERTEX);
	MODELVIEW_MATRIX = mat4(1.0);
	MODELVIEW_NORMAL_MATRIX = mat3(1.0);
}

void fragment() {
	float across = exp(-v_p.x * v_p.x * 4.5);
	float along = 1.0 - v_p.y * v_p.y;
	ALBEDO = tint.rgb * bright;
	EMISSION = tint.rgb * bright * (sky + vec3(glow));
	ALPHA = clamp(v_a * across * along * opacity * COLOR.a, 0.0, 1.0);
}

void light() {
	float through = max(dot(LIGHT, -VIEW), 0.0);
	through *= through;
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * (0.12 + 0.9 * through * through) * lamp;
}
