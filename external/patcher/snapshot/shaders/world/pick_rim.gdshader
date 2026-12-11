shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, fog_disabled;
// The picked asset's glow (asset_pick.gd): a thin shell over it (out along its normals, and drawn a hair nearer - over
// a field's ground, which pulls its own depth), a fresnel rim in a NeonTheme colour and a clear fill, pulsing slowly.
uniform vec3 rim_color : source_color = vec3(0.2, 0.95, 1.0);
uniform float rim_power = 2.0;
uniform float strength = 1.4;
uniform float fill = 0.22;
uniform float shell = 0.03;   // m

void vertex() {
	VERTEX += NORMAL * shell;
	// (its depth pulled nearer as a field's ground pulls its own - farm.gdshader - and a little more: over it, always)
	vec3 vp = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * vec4(vp, 1.0);
	float d = length(vp);
	vec4 pp = PROJECTION_MATRIX * vec4(vp * (max(d - min(0.08 + d * 0.012, d * 0.5), 0.05) / max(d, 0.001)), 1.0);
	POSITION.z = pp.z / pp.w * POSITION.w;
}

void fragment() {
	float f = pow(1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), rim_power);
	float pulse = 0.75 + 0.25 * sin(TIME * 4.0);
	ALBEDO = rim_color * (f * strength + fill) * pulse;
}
