// The title's solid letters (title_flight.gd): polished metal - blue over a white horizon over pink to red, as the word has
// always been - with bevels that catch the light as they turn. COLOR.r: 1 a face, 0.5 a bevel, 0 a side; UV.y 0 its foot .. 1 its head.
shader_type spatial;
render_mode unshaded, cull_back, fog_disabled;

varying vec3 vn_;
varying vec3 vp;

vec3 chrome(float y) {
	vec3 c = mix(vec3(0.85, 0.04, 0.10), vec3(1.0, 0.22, 0.52), smoothstep(0.0, 0.34, y));
	c = mix(c, vec3(1.0, 0.72, 0.92), smoothstep(0.34, 0.56, y));
	c = mix(c, vec3(0.05, 0.13, 0.58), smoothstep(0.575, 0.60, y));
	return mix(c, vec3(0.27, 0.62, 1.0), smoothstep(0.62, 1.0, y));
}

void vertex() {
	vn_ = (MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	vp = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 n = normalize(vn_);
	vec3 r = reflect(normalize(vp), n);
	float y = UV.y;
	vec3 c = chrome(y);
	float side = 1.0 - smoothstep(0.0, 0.4, COLOR.r);
	float bevel = 1.0 - abs(COLOR.r - 0.5) * 2.0;
	// what it mirrors: the violet sky, a bright horizon, the pink ground
	vec3 env = mix(vec3(0.55, 0.06, 0.36), vec3(0.10, 0.10, 0.42), smoothstep(-0.25, 0.35, r.y));
	env += vec3(1.0, 0.75, 0.95) * exp(-pow((r.y - 0.05) / 0.10, 2.0)) * 0.8;
	float lamp = pow(max(dot(r, normalize(vec3(0.35, 0.45, 0.82))), 0.0), 26.0) + 0.6 * pow(max(dot(r, normalize(vec3(-0.75, 0.2, 0.6))), 0.0), 18.0);
	c = mix(c * (0.72 + 0.28 * abs(n.z)), c * 0.30 + env * 0.55, side);
	c = mix(c, c * 0.45 + env * 0.75 + vec3(0.22, 0.24, 0.32), bevel);
	// a band of light crossing the faces as they turn
	float sweep = r.x * 1.1 + r.y * 0.5 + vp.x * 0.05;
	c += vec3(1.0) * exp(-pow((sweep - 0.42) / 0.10, 2.0)) * 0.30 * (1.0 - side);
	c += vec3(1.0, 0.95, 1.0) * lamp * 0.9;
	c += vec3(0.9, 0.25, 0.8) * pow(1.0 - abs(n.z), 3.0) * 0.16;
	ALBEDO = pow(max(c, vec3(0.0)), vec3(2.2));   // (the colours as they are on the screen)
}
