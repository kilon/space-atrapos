// A mote a twister carries (TwisterLook: its particles' quad, turned to the eye):
// a soft puff of dust or a hard little bit of debris (INSTANCE_CUSTOM.y), in the
// colour its particle gives it, lit by the sun and the sky as the funnel is;
// embers (a fire whirl's) glow of themselves.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

uniform vec4 sun_col = vec4(1.0, 0.97, 0.93, 1.0);
uniform vec4 ambient = vec4(0.4, 0.43, 0.48, 1.0);
uniform float glow_k = 0.0;         // (embers: their own light)
uniform float soft = 1.0;           // (how soft a puff's edge)

varying float v_hard;

void vertex() {
	float t = INSTANCE_CUSTOM.x;
	mat4 w = mat4(normalize(INV_VIEW_MATRIX[0]), normalize(INV_VIEW_MATRIX[1]), normalize(INV_VIEW_MATRIX[2]), MODEL_MATRIX[3]);
	w = w * mat4(vec4(cos(t), -sin(t), 0.0, 0.0), vec4(sin(t), cos(t), 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	float s = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * w * mat4(vec4(s, 0.0, 0.0, 0.0), vec4(0.0, s, 0.0, 0.0), vec4(0.0, 0.0, s, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	v_hard = INSTANCE_CUSTOM.y;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	// (a puff: soft all the way out; a bit: an uneven chip with a firm edge)
	float chip = 1.0 - smoothstep(0.55, 0.75, r + 0.22 * sin(atan(p.y, p.x) * 3.0 + COLOR.r * 40.0));
	float puff = pow(clamp(1.0 - r, 0.0, 1.0), 1.0 + soft);
	float a = mix(puff, chip, v_hard);
	vec3 light = ambient.rgb + sun_col.rgb * 0.7;
	ALBEDO = COLOR.rgb * mix(light, vec3(1.0) + light, clamp(glow_k, 0.0, 1.0)) * (1.0 + glow_k * 2.0 * v_hard);
	ALPHA = a * COLOR.a;
}
