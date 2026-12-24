// A hailstone hopping off what it landed on (WeatherLook "hop"): a small round stone turned to the eye, its hop lifted onto
// the ground, the quay, the water or the roof under it (rain_floor.gdshaderinc).
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled, fog_disabled;

#include "res://shaders/world/rain_floor.gdshaderinc"

uniform vec4 tint : source_color = vec4(0.9, 0.95, 1.0, 1.0);
uniform sampler2D stone_tex : source_color;
uniform float opacity = 1.0;
uniform float bright = 1.0;
uniform float floor_y = 0.0;         // (the height they start from, in their frame)
varying float v_on;

void vertex() {
	vec3 c = MODEL_MATRIX[3].xyz;
	vec3 up = normalize(MODEL_MATRIX[1].xyz);
	vec2 h = rain_floor((to_frame * vec4(c, 1.0)).xz);
	v_on = h.y;
	c += up * (h.x - floor_y);
	float size = length(MODEL_MATRIX[1].xyz) * h.y;
	VERTEX = (VIEW_MATRIX * vec4(c, 1.0)).xyz + vec3(VERTEX.xy * size, 0.0);
	MODELVIEW_MATRIX = mat4(1.0);
	MODELVIEW_NORMAL_MATRIX = mat3(1.0);
}

void fragment() {
	vec4 t = texture(stone_tex, UV);
	ALBEDO = t.rgb * tint.rgb * bright;
	ALPHA = clamp(t.a * 0.95 * opacity * v_on, 0.0, 1.0);
}
