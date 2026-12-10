shader_type spatial;
// The wireframe at a width of its own (Settings > Editor's "Wireframe width" - cage_prefs.gd): each edge a strip of two
// triangles, both ends carrying the other end in CUSTOM0.xyz and its side (+1 / -1) in CUSTOM0.w, opened out on screen
// to `width_px` pixels - the same width near and far, nothing rebuilt as the camera moves. Lifted towards the camera
// like the editor's other overlays (mesh_view.gd OVERLAY_SHADER's `bias`).
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec4 tint : source_color = vec4(1.0);
uniform float bias = 0.004;
uniform float width_px = 2.0;

vec4 lifted(mat4 mv, vec3 p, mat4 proj) {
	vec4 v = mv * vec4(p, 1.0);
	if (proj[3][3] == 0.0) {
		v.xyz *= 1.0 - bias * 4.0;
	} else {
		v.z += bias * 10.0;
	}
	return v;
}

void vertex() {
	vec4 cv = PROJECTION_MATRIX * lifted(MODELVIEW_MATRIX, VERTEX, PROJECTION_MATRIX);
	vec4 co = PROJECTION_MATRIX * lifted(MODELVIEW_MATRIX, CUSTOM0.xyz, PROJECTION_MATRIX);
	vec2 half_vp = VIEWPORT_SIZE * 0.5;
	vec2 sv = cv.xy / max(cv.w, 1e-5) * half_vp;
	vec2 so = co.xy / max(co.w, 1e-5) * half_vp;
	vec2 d = so - sv;
	float l = length(d);
	vec2 n = l > 1e-6 ? vec2(-d.y, d.x) / l : vec2(0.0);
	cv.xy += n * CUSTOM0.w * width_px * 0.5 / half_vp * cv.w;
	POSITION = cv;
}

void fragment() {
	ALBEDO = tint.rgb;
	ALPHA = tint.a;
}
