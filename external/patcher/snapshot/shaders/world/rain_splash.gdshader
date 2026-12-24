// A drop's splash on the ground (WeatherLook "splash"): a ring running out over the wet (the mesh's flat card, UV2.x 0) and a
// little crown of droplets thrown up out of it, falling back (its upright card, turned to the eye about the up, UV2.x 1).
// Lit as the drops are (rain.gdshader). INSTANCE_CUSTOM.y: how far through its life.
shader_type spatial;
render_mode cull_disabled, depth_draw_never, blend_mix, shadows_disabled, specular_disabled, ambient_light_disabled, fog_disabled;

uniform vec4 tint : source_color = vec4(0.9, 0.95, 1.0, 1.0);
uniform vec3 sky = vec3(0.3, 0.32, 0.36);
uniform float opacity = 1.0;
uniform float bright = 1.0;
uniform float glow = 0.0;
uniform float near = 1.0;
uniform float lamp = 0.6;

#include "res://shaders/world/rain_floor.gdshaderinc"

varying float v_t;
varying float v_up;
varying float v_seed;
varying float v_px;
varying float v_on;

float hash(float n) { return fract(sin(n * 12.9898) * 43758.5453); }

void vertex() {
	v_t = INSTANCE_CUSTOM.y;
	v_up = UV2.x;
	v_seed = hash(float(INSTANCE_ID) + INSTANCE_CUSTOM.z);
	vec3 c = MODEL_MATRIX[3].xyz;
	vec3 up = normalize(MODEL_MATRIX[1].xyz);
	vec3 at = (to_frame * vec4(c, 1.0)).xyz;
	vec2 h = rain_floor(at.xz);   // (onto what's under it: the ground, a canal's water, a roof)
	v_on = h.y;
	vec3 lift = up * (h.x + 0.02 - at.y);
	c += lift;
	float size = length(MODEL_MATRIX[1].xyz);
	vec3 to = c - CAMERA_POSITION_WORLD;
	float d = length(to);
	v_px = 2.0 * d / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y) / (size * 0.09);
	if (v_up > 0.5) {
		vec3 side = normalize(cross(up, to) + vec3(1e-5));
		VERTEX = (VIEW_MATRIX * vec4(c + (side * VERTEX.x + up * VERTEX.y) * size, 1.0)).xyz;
	} else {
		VERTEX = (VIEW_MATRIX * vec4((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz + lift, 1.0)).xyz;
	}
	NORMAL = normalize(-VERTEX);
	MODELVIEW_MATRIX = mat4(1.0);
	MODELVIEW_NORMAL_MATRIX = mat3(1.0);
}

void fragment() {
	float a = 0.0;
	float go = 1.0 - v_t;
	if (v_up < 0.5) {
		vec2 p = UV * 2.0 - 1.0;
		float r = length(p);
		float at = 0.15 + 0.75 * sqrt(v_t);
		float w = max(0.07, v_px * 0.7);
		a = exp(-pow((r - at) / w, 2.0)) * go * go * 0.6 * min(0.07 / v_px, 1.0) * step(r, 1.0);
	} else {
		vec2 p = vec2(UV.x * 2.0 - 1.0, (1.0 - UV.y) * 2.0);
		for (int i = 0; i < 6; i++) {
			float h = hash(v_seed * 91.0 + float(i) * 3.1);
			float h2 = hash(v_seed * 37.0 + float(i) * 7.7);
			vec2 v = vec2((h - 0.5) * 1.7, 2.6 + 3.2 * h2);
			vec2 q = p - vec2(v.x * v_t, v.y * v_t - 5.2 * v_t * v_t);
			vec2 dir = normalize(vec2(v.x, v.y - 10.4 * v_t) + vec2(1e-4));
			q = vec2(dot(q, dir) * 0.45, dot(q, vec2(-dir.y, dir.x)));   // (drawn out the way it flies)
			float rad = mix(0.022, 0.05, h2) * (1.0 - 0.5 * v_t);
			float w = max(rad, v_px * 0.7);
			a += exp(-dot(q, q) / (w * w) * 1.4) * min(rad * rad / (w * w) * 1.8, 1.0);
		}
		a *= step(0.0, p.y) * smoothstep(0.0, 0.06, v_t) * smoothstep(0.0, 0.35, go) * 0.55;
	}
	ALBEDO = tint.rgb * bright;
	EMISSION = tint.rgb * bright * (sky + vec3(glow));
	ALPHA = clamp(a * opacity * v_on, 0.0, 1.0);
}

void light() {
	float through = max(dot(LIGHT, -VIEW), 0.0);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * (0.2 + 0.6 * through * through) * lamp;
}
